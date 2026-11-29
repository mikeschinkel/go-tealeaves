#!/usr/bin/env bash
# ── DO NOT EDIT ─────────────────────────────────────────────────────
# Part of E-2440's verify.toml suite. Edit it only if you ARE E-2440.
#
# Usage: checks.sh <check>. Runs one of the checks verify.toml names. Each
# prints a line per failure and exits non-zero on any.
set -uo pipefail
source "${ENDLESS_VERIFY_DIR}/env.sh"

status=0

# fail prints why a check failed and marks it failed
fail() {
    echo "FAIL: $*"
    status=1
}

# replaces prints one "old => new" line per replace directive in a go.mod
replaces() {
    go mod edit -json "$1/go.mod" | jq -r '.Replace // [] | .[] | "\(.Old.Path) => \(.New.Path)"'
}

# published reports whether proxy.golang.org serves a module at a version
published() {
    curl -sf -o /dev/null "https://proxy.golang.org/$1/@v/$2.info"
}

# vet_test: every module vets and passes go test -race against its requires
vet_test() {
    local dir out
    for dir in "${ALL_MODULES[@]}"; do
        out=$(cd "${dir}" && go vet ./... 2>&1 && go test -race ./... 2>&1) \
            || fail "${dir}: go vet or go test -race failed"$'\n'"${out}"
    done
}

# lint: every module lints clean with golangci-lint v2.15.0
lint() {
    local dir out
    for dir in "${ALL_MODULES[@]}"; do
        out=$(cd "${dir}" && "${LINT}" run ./... 2>&1) \
            || fail "${dir}: golangci-lint reports issues"$'\n'"${out}"
    done
}

# no_replace: publishable modules carry no replace (P1)
no_replace() {
    local dir got
    for dir in "${PUBLISHABLE[@]}"; do
        got=$(replaces "${dir}")
        [[ -z "${got}" ]] || fail "${dir}/go.mod has replace directives: ${got}"
    done
}

# published_requires: publishable modules require only published or proposed
# versions, and go-dt at v0.6.1 or later (P2)
published_requires() {
    local dir path version module newest
    for dir in "${PUBLISHABLE[@]}"; do
        while read -r path version; do
            [[ -z "${path}" ]] && continue
            if [[ "${path}" == github.com/mikeschinkel/go-dt ]]; then
                newest=$(printf '%s\n%s\n' v0.6.1 "${version}" | sort -V | tail -n 1)
                [[ "${newest}" == "${version}" ]] || fail "${dir} requires go-dt ${version}, older than v0.6.1"
            fi
            module=${path#"${TL}/"}
            if [[ "${module}" != "${path}" && "${PROPOSED[${module}]:-}" == "${version}" ]]; then
                continue
            fi
            published "${path}" "${version}" \
                || fail "${dir} requires ${path} ${version}, which is neither published nor proposed"
        done < <(go mod edit -json "${dir}/go.mod" \
            | jq -r '.Require // [] | .[] | select(.Path | startswith("github.com/mikeschinkel/")) | "\(.Path) \(.Version)"')
    done
}

# examples: each example module replaces every go-tealeaves module it requires
# and nothing else, requires out-of-repo modules at published versions, and
# is tidy and vets with no proposed tag reachable (P3, ED-1643)
examples() {
    local dir own expected got path version out
    for dir in "${ALL_MODULES[@]}"; do
        [[ "${dir}" == */examples ]] || continue
        own=${dir%/examples}
        expected=$(go mod edit -json "${dir}/go.mod" \
            | jq -r --arg tl "${TL}/" '.Require // [] | .[] | select(.Path | startswith($tl)) | .Path' \
            | while read -r path; do
                if [[ "${path#"${TL}/"}" == "${own}" ]]; then
                    echo "${path} => ../"
                else
                    echo "${path} => ../../${path#"${TL}/"}"
                fi
            done | sort)
        got=$(replaces "${dir}" | sort)
        [[ "${got}" == "${expected}" ]] \
            || fail "${dir} replaces"$'\n'"${got}"$'\n'"want"$'\n'"${expected}"
        while read -r path version; do
            [[ -z "${path}" ]] && continue
            published "${path}" "${version}" || fail "${dir} requires unpublished ${path} ${version}"
        done < <(go mod edit -json "${dir}/go.mod" \
            | jq -r --arg tl "${TL}/" '.Require // [] | .[] | select(.Path | startswith("github.com/mikeschinkel/") and (startswith($tl) | not)) | "\(.Path) \(.Version)"')
        out=$(cd "${dir}" && export GOPROXY=https://proxy.golang.org GONOSUMDB='' \
            GOMODCACHE="${SCRATCH}/modcache-public" && go mod tidy -diff 2>&1 && go vet ./... 2>&1) \
            || fail "${dir} is not tidy or does not vet against published modules alone"$'\n'"${out}"
    done
}

# tidy: every go.mod is tidy as CI sees it (P5)
tidy() {
    local dir out
    for dir in "${ALL_MODULES[@]}"; do
        out=$(cd "${dir}" && go mod tidy -diff 2>&1) || fail "${dir} is not tidy"$'\n'"${out}"
    done
}

# just_work: just work writes a go.work over every module, including one it
# has never heard of (P8)
just_work() {
    local tree="${SCRATCH}/work-tree" out listed expected
    rm -rf "${tree}" && cp -R "${TREE}" "${tree}"
    mkdir -p "${tree}/newmod" && printf 'module example.com/newmod\n\ngo 1.27.0\n' >"${tree}/newmod/go.mod"
    if ! out=$(cd "${tree}" && GOWORK='' just work 2>&1); then
        fail "just work failed"$'\n'"${out}"
        return
    fi
    listed=$(cd "${tree}" && GOWORK="${tree}/go.work" go work edit -json | jq -r '.Use[].DiskPath' | sed 's|^\./||' | sort)
    expected=$(cd "${tree}" && find . -name go.mod -not -path './.endless/*' | sed 's|^\./||; s|/go.mod$||' | sort)
    [[ "${listed}" == "${expected}" ]] || fail "go.work uses"$'\n'"${listed}"$'\n'"want"$'\n'"${expected}"
}

# just_build: just build writes bin/tlcli (P17)
just_build() {
    local out
    out=$(cd "${TREE}" && rm -f go.work && just build 2>&1) || { fail "just build failed"$'\n'"${out}"; return; }
    [[ -x "${TREE}/bin/tlcli" ]] || fail "just build did not write bin/tlcli"
}

# dispatch_form: test.yml's dropdown lists every module dir, and its select
# step picks the dropdown's module, the text field's modules over it, every
# module for "all" or no input, and refuses a dir with no go.mod (P25)
dispatch_form() {
    local want got pick out
    want=$(printf '%s\n' "${ALL_MODULES[@]}")
    got=$(yq '.on.workflow_dispatch.inputs.module.options[]' .github/workflows/test.yml | grep -vx all | sort)
    [[ "${got}" == "${want}" ]] || fail "the dropdown lists"$'\n'"${got}"$'\n'"want"$'\n'"${want}"
    pick="${SCRATCH}/pick.sh"
    yq '.jobs.select.steps[] | select(.id == "pick") | .run' .github/workflows/test.yml >"${pick}"
    out="${SCRATCH}/pick.out"
    # pick_case MODULE MODULES WANT: the select step outputs WANT
    pick_case() {
        : >"${out}"
        GITHUB_OUTPUT="${out}" GITHUB_STEP_SUMMARY=/dev/null MODULE=$1 MODULES=$2 bash "${pick}" >/dev/null 2>&1 \
            || { fail "select with module='$1' modules='$2' failed"; return; }
        [[ "$(cat "${out}")" == "modules=$3" ]] || fail "select with module='$1' modules='$2' gave $(cat "${out}"), want modules=$3"
    }
    pick_case "" "" "${ALL_MODULES[*]}"
    pick_case all "" "${ALL_MODULES[*]}"
    pick_case teagrid "" "teagrid"
    pick_case teagrid "teautils cmd/tlcli" "teautils cmd/tlcli"
    pick_case all "all" "${ALL_MODULES[*]}"
    : >"${out}"
    if GITHUB_OUTPUT="${out}" GITHUB_STEP_SUMMARY=/dev/null MODULE=all MODULES=nosuchmod bash "${pick}" >/dev/null 2>&1; then
        fail "select accepted nosuchmod, which holds no go.mod"
    fi
    for job in test tidy lint; do
        [[ "$(yq ".jobs.${job}.needs" .github/workflows/test.yml)" == select ]] || fail "job ${job} does not need select"
        yq ".jobs.${job}.steps[-1].run" .github/workflows/test.yml | grep -q 'for dir in \$MODULES' \
            || fail "job ${job} does not loop over the selected modules"
    done
}

# release_dry_run: release.sh --dry-run pushes main, then per tier tests the
# tier on Actions and releases each tag at the pushed commit with its notes;
# then tests every module, deploys the docs, and only then asks the proxy for
# the tags (P26, P30)
release_dry_run() {
    local out want sha got first repo clone
    bash -n "${ENDLESS_VERIFY_DIR}/release.sh" || fail "release.sh has a syntax error"
    # release.sh runs from the main checkout and refuses one with uncommitted
    # work. A dry run only reads refs, so run it in a clone of the main
    # repository with the same main and origin/main, holding this commit's
    # release.sh and release.json: the check then tests the script, not
    # whatever is in progress in the main checkout.
    repo="$(dirname "$(git rev-parse --path-format=absolute --git-common-dir)")"
    clone="${SCRATCH}/release-clone"
    rm -rf "${clone}"
    git clone -q --shared --branch main "${repo}" "${clone}" || { fail "cannot clone ${repo}"; return; }
    git -C "${clone}" remote set-url origin "$(git -C "${repo}" remote get-url origin)"
    git -C "${clone}" update-ref refs/remotes/origin/main "$(git -C "${repo}" rev-parse origin/main)"
    mkdir -p "${clone}/.endless/tasks/e-2440"
    cp "${ENDLESS_VERIFY_DIR}/release.sh" "${ENDLESS_VERIFY_DIR}/release.json" "${clone}/.endless/tasks/e-2440/"
    out=$("${clone}/.endless/tasks/e-2440/release.sh" --dry-run 2>&1) || { fail "release.sh --dry-run failed"$'\n'"${out}"; return; }
    sha=$(git -C "${clone}" rev-parse main)
    want="$(jq -r '.releases[] | "\(.module) \(.tag)"' "${ENDLESS_VERIFY_DIR}/release.json")"
    # The order of the steps the dry run prints, reduced to one line each
    got=$(grep -Eo '\$ git push origin main|gh workflow run test.yml --ref main -f modules="[^"]*"|gh release create [^ ]+ --target [0-9a-f]+|proxy.golang.org/[^ ]+\.info' <<<"${out}")
    [[ "$(head -n 1 <<<"${got}")" == '$ git push origin main' ]] || fail "the dry run does not push main first"
    [[ "$(grep 'gh workflow run test.yml' <<<"${got}" | tail -n 1)" == 'gh workflow run test.yml --ref main -f modules="all"' ]] \
        || fail "the dry run's last test run is not of every module"
    # The push carries an empty [skip ci] commit, and the docs deploy comes last
    grep -n -e 'git commit -q --allow-empty -m Release .*\[skip ci\]' -e '\$ git push origin main' \
        -e 'gh workflow run' <<<"${out}" | head -n 2 | grep -q 'skip ci' \
        || fail "the dry run does not commit [skip ci] before pushing main"
    [[ "$(grep -E 'gh workflow run' <<<"${out}" | tail -n 1)" == *"gh workflow run deploy-docs.yml --ref main" ]] \
        || fail "the dry run does not deploy the docs last"
    while read -r module tag; do
        # A tag already on origin is reported and skipped, not recreated; one
        # that is not is released at main with release.json's notes
        if grep -qF "  ${module}/${tag} already exists on origin; not recreating it" <<<"${out}"; then
            awk -v m="${module}" -v t="${tag}" '
                /modules="all"/ { all = NR }
                index($0, "go-tealeaves/" m "/@v/" t ".info") { polled = NR }
                END { exit !(all && polled > all) }' <<<"${got}" \
                || fail "the dry run does not ask the proxy for ${module}/${tag} after testing every module"
            continue
        fi
        grep -q "gh release create ${module}/${tag} --target ${sha}" <<<"${got}" \
            || fail "the dry run neither releases ${module}/${tag} at ${sha} nor reports it exists"
        first=$(jq -r --arg m "${module}" '.releases[] | select(.module == $m) | .notes[0]' \
            "${ENDLESS_VERIFY_DIR}/release.json")
        grep -qF -- "| ${first}" <<<"${out}" \
            || fail "the dry run does not show release.json's notes for ${module}"
        # A tier's tag comes after the test run that names its module. The
        # proxy is asked for it only after the test of every module, so no
        # tier waits on proxy.golang.org.
        awk -v m="${module}" -v t="${tag}" '
            /gh workflow run/ && $0 ~ ("[\" ]" m "[\" ]") && !tested { tested = NR }
            index($0, "gh release create " m "/" t " ") { released = NR }
            /modules="all"/ { all = NR }
            index($0, "go-tealeaves/" m "/@v/" t ".info") { polled = NR }
            END { exit !(tested && released > tested && all > released && polled > all) }' <<<"${got}" \
            || fail "the dry run does not test, then release ${module}/${tag}, then ask the proxy for it after testing every module"
    done <<<"${want}"
}

# release_notes: every release in release.json has a tier, a module holding a
# go.mod, a tag, and notes that mark code with backticks (P27)
release_notes() {
    local f="${ENDLESS_VERIFY_DIR}/release.json" module bad
    bad=$(jq -r '.releases[] | select((.tier | type) != "number" or (.tag | type) != "string"
        or (.notes | type) != "array" or (.notes | length) == 0
        or ((.notes | join("\n")) | contains("`") | not)) | .module' "${f}")
    [[ -z "${bad}" ]] || fail "release.json entries lacking a tier, a tag or notes with backticks: ${bad}"
    for module in $(jq -r '.releases[].module' "${f}"); do
        [[ -f "${module}/go.mod" ]] || fail "release.json releases ${module}, which holds no go.mod"
    done
    [[ "$(jq -r .module_root "${f}")" == "${TL}" ]] || fail "release.json's module_root is not ${TL}"
}

# go_version: every go.mod says go 1.27.0 with no toolchain line (baseline)
go_version() {
    local dir got
    for dir in "${ALL_MODULES[@]}"; do
        got=$(go mod edit -json "${dir}/go.mod" | jq -r '"\(.Go) \(.Toolchain // "")"')
        [[ "${got}" == "1.27.0 " ]] || fail "${dir}/go.mod says go/toolchain '${got}'"
    done
}

"$1"
exit "${status}"
