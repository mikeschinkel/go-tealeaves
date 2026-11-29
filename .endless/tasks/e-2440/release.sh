#!/usr/bin/env bash
# release.sh releases go-tealeaves' modules tier by tier, testing each tier on
# GitHub Actions before tagging it.
#
# Usage: release.sh [--dry-run] [--from-tier N] [--file release.json]
#
# Run it in a tmux pane: it takes a while and reports as it goes. It works on
# the main checkout of the repo it sits in, which must be on main. It reads the
# tags to make from a JSON file, release.json beside itself by default:
#
#   { "module_root": "github.com/<owner>/<repo>",
#     "releases": [ { "tier": 0, "module": "teacolor", "tag": "v0.1.1",
#                     "notes": ["Markdown line", ...] }, ... ] }
#
# Other keys are ignored. notes, joined with newlines, is the GitHub release
# body. To release again, edit the JSON, not this script. It:
#
#   1. pushes main to origin behind an empty "[skip ci]" commit, so the push
#      starts no workflow: until the last tier is tagged, test.yml would fail
#      on modules requiring tags that don't exist yet, and deploy-docs.yml
#      would publish the site ahead of the release
#   2. for each tier, from --from-tier (default 0):
#        a. runs test.yml on Actions for the tier's modules, through its
#           workflow_dispatch form, and waits for it to pass. Tier N's
#           modules require tier N-1's tags, which test.yml fetches straight
#           from GitHub (its GOPRIVATE), so this proves they build against
#           those tags without waiting for proxy.golang.org.
#        b. creates each module's tag and GitHub release at the pushed commit
#   3. runs test.yml on Actions for every module and waits for it to pass
#   4. runs deploy-docs.yml and waits for it to pass
#   5. asks proxy.golang.org for every tag, which also makes it fetch them,
#      and reports any it does not serve yet. That is what `go get` uses, but
#      nothing here depends on it, so it warns rather than stops.
#
# Any failure stops the script with what failed, the failing log's tail, and
# the --from-tier to resume from. A tag that already exists is not recreated,
# so resuming from a tier that was partly released is safe.
#
# --dry-run prints what each step would do and changes nothing.
#
# gh authenticates from your keychain: the script unsets GH_TOKEN,
# GITHUB_TOKEN and their enterprise forms, which gh would otherwise prefer.

set -euo pipefail

HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
POLL_SECONDS=15
PROXY_TIMEOUT_SECONDS=1200

dry_run=no
from_tier=0
file="${HERE}/release.json"

# Use the gh login in the keychain, never a token from the environment
unset GH_TOKEN GITHUB_TOKEN GH_ENTERPRISE_TOKEN GITHUB_ENTERPRISE_TOKEN

say() {
    printf '\n\033[1m[%s] %s\033[0m\n' "$(date +%H:%M:%S)" "$*"
}

# die prints why the release stopped and how to go on, then exits
die() {
    printf '\n\033[1;31mRELEASE STOPPED:\033[0m %s\n' "$1" >&2
    shift
    local line
    for line in "$@"; do
        printf '  %s\n' "${line}" >&2
    done
    exit 1
}

# run prints a command that changes something, and runs it unless --dry-run
run() {
    printf '  $ %s\n' "$*"
    if [[ "${dry_run}" == no ]]; then
        "$@"
    fi
}

usage() {
    sed -n '5p' "${BASH_SOURCE[0]}" | sed 's/^# //'
    exit 2
}

while (($# > 0)); do
    case "$1" in
    --dry-run) dry_run=yes ;;
    --from-tier)
        [[ $# -ge 2 && "$2" =~ ^[0-9]+$ ]] || usage
        from_tier=$2
        shift
        ;;
    --file)
        [[ $# -ge 2 ]] || usage
        file=$2
        shift
        ;;
    *) usage ;;
    esac
    shift
done

# --- Preflight -------------------------------------------------------------

for tool in gh git jq curl; do
    command -v "${tool}" >/dev/null || die "${tool} is not installed."
done
if [[ "${dry_run}" == no ]]; then
    gh auth status >/dev/null 2>&1 || die "gh is not logged in." "Run: gh auth login"
fi

ROOT="$(git -C "${HERE}" rev-parse --path-format=absolute --git-common-dir)"
ROOT="$(dirname "${ROOT}")"
cd "${ROOT}"

branch="$(git symbolic-ref --short HEAD)"
[[ "${branch}" == main ]] || die "the main checkout (${ROOT}) is on ${branch}, not main."
dirty="$(git status --porcelain --untracked-files=no -- . ':(exclude).endless')"
[[ -z "${dirty}" ]] || die "the main checkout has uncommitted changes:" "${dirty}"

[[ -f "${file}" ]] || die "${file} does not exist."
jq -e . "${file}" >/dev/null 2>&1 || die "${file} is not valid JSON."
TL="$(jq -r '.module_root // empty' "${file}")"
[[ -n "${TL}" ]] || die "${file} has no module_root."
bad="$(jq -r '.releases // [] | to_entries[] | .value as $r
    | select(($r.tier | type) != "number" or ($r.module | type) != "string"
        or ($r.tag | type) != "string" or ($r.notes | type) != "array" or ($r.notes | length) == 0)
    | "releases[\(.key)] (\($r.module // "no module"))"' "${file}")"
[[ -z "${bad}" ]] || die "${file} has releases missing a numeric tier, a module, a tag or notes:" "${bad}"
[[ "$(jq '.releases | length' "${file}")" -gt 0 ]] || die "${file} lists no releases."

# again is the command that resumes this release
again="${BASH_SOURCE[0]}"
if [[ "${file}" != "${HERE}/release.json" ]]; then
    again+=" --file ${file}"
fi

# NOTES holds each release's body, one file per module, written from the JSON
NOTES="$(mktemp -d)"
trap 'rm -rf "${NOTES}"' EXIT

# TIERS[i] holds "module:tag" pairs for tier i, space-separated
declare -a TIERS=()
last_tier=0
while IFS=$'\t' read -r tier module tag; do
    mkdir -p "${NOTES}/$(dirname "${module}")"
    jq -r --arg m "${module}" '.releases[] | select(.module == $m) | .notes | join("\n")' \
        "${file}" >"${NOTES}/${module}.md"
    TIERS[tier]="${TIERS[tier]:-} ${module}:${tag}"
    if ((tier > last_tier)); then
        last_tier=${tier}
    fi
done < <(jq -r '.releases[] | [.tier, .module, .tag] | @tsv' "${file}")
# --from-tier one past the last tier skips to the final test of every module
((from_tier <= last_tier + 1)) || die "--from-tier ${from_tier} is past the last tier, ${last_tier}."

# --- Helpers ---------------------------------------------------------------

# tag_exists reports whether origin has a tag
tag_exists() {
    git ls-remote --exit-code --tags origin "refs/tags/$1" >/dev/null 2>&1
}

# published reports whether proxy.golang.org serves a module at a version
published() {
    curl -sf -o /dev/null "https://proxy.golang.org/${TL}/$1/@v/$2.info"
}

# test_on_actions runs test.yml for the given module dirs ("all" for every
# module) and waits for it, stopping the release if it fails
test_on_actions() {
    local what=$1 modules=$2 resume=$3
    local out id url head conclusion

    say "Testing ${what} on GitHub Actions: ${modules}"
    if [[ "${dry_run}" == yes ]]; then
        printf '  $ gh workflow run test.yml --ref main -f modules="%s"\n' "${modules}"
        printf '  $ gh run watch <run> --exit-status\n'
        return
    fi
    out="$(gh workflow run test.yml --ref main -f modules="${modules}" 2>&1)" \
        || die "gh could not start test.yml." "${out}" \
        "test.yml must be on origin/main with its workflow_dispatch form."
    id="$(grep -Eo 'actions/runs/[0-9]+' <<<"${out}" | grep -Eo '[0-9]+$' | tail -n 1 || true)"
    if [[ -z "${id}" ]]; then
        # Older gh prints no URL: take the newest dispatch run of test.yml
        sleep 5
        id="$(gh run list --workflow test.yml --event workflow_dispatch --branch main \
            --limit 1 --json databaseId --jq '.[0].databaseId')"
    fi
    url="$(gh run view "${id}" --json url --jq .url)"
    echo "  run: ${url}"
    head="$(gh run view "${id}" --json headSha --jq .headSha)"
    [[ "${head}" == "${SHA}" ]] || die "the test run is testing ${head}, not the pushed commit ${SHA}." \
        "Someone pushed to main during the release. Check main, then resume:" "${resume}"

    gh run watch "${id}" --exit-status --interval "${POLL_SECONDS}" || true
    conclusion="$(gh run view "${id}" --json conclusion --jq .conclusion)"
    if [[ "${conclusion}" != success ]]; then
        echo "  Last lines of the failing jobs' logs:" >&2
        gh run view "${id}" --log-failed 2>/dev/null | tail -n 60 | sed 's/^/    /' >&2 || true
        die "${what} did not pass on GitHub Actions (${conclusion})." \
            "Run: ${url}" \
            "This tier's tags are created only after it passes." \
            "Fix it on a task branch, land it, then resume (it pushes the new main):" \
            "${resume}"
    fi
    echo "  passed"
}

# --- Release ---------------------------------------------------------------

say "Pushing main to origin, starting no workflow"
run git fetch -q origin main
if [[ "$(git rev-parse main)" == "$(git rev-parse origin/main)" ]]; then
    echo "  origin/main is already main; nothing to push"
else
    # GitHub starts no push workflow when the pushed head's message says [skip ci]
    if ! git log -1 --format=%s main | grep -qF '[skip ci]'; then
        run git commit -q --allow-empty -m "Release the tags in $(basename "${file}") [skip ci]"
    fi
    run git push origin main
fi
SHA="$(git rev-parse main)"
if [[ "${dry_run}" == no ]]; then
    [[ "$(git rev-parse origin/main)" == "${SHA}" ]] || die "origin/main is not ${SHA} after the push."
fi
echo "  releasing commit ${SHA}"

for ((tier = from_tier; tier <= last_tier; tier++)); do
    pairs="${TIERS[tier]:-}"
    [[ -n "${pairs}" ]] || continue
    resume="${again} --from-tier ${tier}"
    modules=""
    for pair in ${pairs}; do
        modules+=" ${pair%%:*}"
    done
    modules="${modules# }"

    test_on_actions "tier ${tier}" "${modules}" "${resume}"

    say "Releasing tier ${tier}"
    for pair in ${pairs}; do
        module=${pair%%:*}
        tag=${pair##*:}
        if tag_exists "${module}/${tag}"; then
            echo "  ${module}/${tag} already exists on origin; not recreating it"
            continue
        fi
        if [[ "${dry_run}" == yes ]]; then
            sed 's/^/      | /' "${NOTES}/${module}.md"
        fi
        run gh release create "${module}/${tag}" --target "${SHA}" --latest=false \
            --title "${module} ${tag}" --notes-file "${NOTES}/${module}.md" \
            || die "gh could not create ${module}/${tag}." \
            "The tags before it in tier ${tier} exist; they are not recreated on resume:" "${resume}"
    done
done

test_on_actions "every module" "all" "${again} --from-tier $((last_tier + 1))   # every tag exists; this reruns only the final test"

say "Deploying the docs site"
if [[ "${dry_run}" == yes ]]; then
    printf '  $ gh workflow run deploy-docs.yml --ref main\n'
    printf '  $ gh run watch <run> --exit-status\n'
else
    out="$(gh workflow run deploy-docs.yml --ref main 2>&1)" || die "gh could not start deploy-docs.yml." "${out}" \
        "Every tag is released; only the docs are left. Run it from the Actions tab."
    id="$(grep -Eo 'actions/runs/[0-9]+' <<<"${out}" | grep -Eo '[0-9]+$' | tail -n 1 || true)"
    if [[ -z "${id}" ]]; then
        sleep 5
        id="$(gh run list --workflow deploy-docs.yml --event workflow_dispatch --branch main \
            --limit 1 --json databaseId --jq '.[0].databaseId')"
    fi
    url="$(gh run view "${id}" --json url --jq .url)"
    echo "  run: ${url}"
    gh run watch "${id}" --exit-status --interval "${POLL_SECONDS}" \
        || die "deploy-docs.yml failed." "Run: ${url}" \
        "Every tag is released; only the docs are left. Fix the site, then rerun it from the Actions tab."
fi

# proxy.golang.org is what `go get` uses, but nothing above depends on it: ask
# it for every tag, which also makes it fetch them, and report what it does not
# serve yet rather than stop
say "Asking proxy.golang.org for every tag"
pending=()
while IFS=$'\t' read -r module tag; do
    pending+=("${module}:${tag}")
done < <(jq -r '.releases[] | [.module, .tag] | @tsv' "${file}")
if [[ "${dry_run}" == yes ]]; then
    for pair in "${pending[@]}"; do
        echo "  $ curl https://proxy.golang.org/${TL}/${pair%%:*}/@v/${pair##*:}.info (until it answers, at most ${PROXY_TIMEOUT_SECONDS}s for all)"
    done
    pending=()
fi
waited=0
while ((${#pending[@]} > 0)); do
    still=()
    for pair in "${pending[@]}"; do
        if published "${pair%%:*}" "${pair##*:}"; then
            echo "  ${pair%%:*} ${pair##*:} is served"
        else
            still+=("${pair}")
        fi
    done
    pending=("${still[@]+"${still[@]}"}")
    ((${#pending[@]} > 0 && waited < PROXY_TIMEOUT_SECONDS)) || break
    sleep "${POLL_SECONDS}"
    waited=$((waited + POLL_SECONDS))
done
if ((${#pending[@]} > 0)); then
    printf '\n\033[1;33mWARNING:\033[0m proxy.golang.org does not serve these yet after %ss:\n' "${PROXY_TIMEOUT_SECONDS}"
    for pair in "${pending[@]}"; do
        printf '  https://proxy.golang.org/%s/%s/@v/%s.info\n' "${TL}" "${pair%%:*}" "${pair##*:}"
    done
    echo "  Every tag exists on GitHub, and the release is otherwise done. The proxy"
    echo "  fetches them on a later request; rerun this to ask again:"
    echo "  ${again} --from-tier $((last_tier + 1))"
fi

say "Released every tier of ${file} at ${SHA}"
