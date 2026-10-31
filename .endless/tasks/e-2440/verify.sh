#!/usr/bin/env bash
# ── DO NOT EDIT ─────────────────────────────────────────────────────
# This suite belongs to E-2440 and records what was true when E-2440
# landed. Edit it only if you ARE E-2440. If your change breaks an
# assertion here, leave it alone — see .endless/tasks/CLAUDE.md.
source "$(dirname "${BASH_SOURCE[0]}")/../_harness.sh"

set -u

# Every module is checked as CI sees it: against its go.mod's requires, with
# no go.work. A gotest check cannot reach a nested module (endless E-2438),
# so each one is a `cd <dir> && go ...`.
export GOWORK=off

ROOT="$(git -C "${ENDLESS_VERIFY_DIR}" rev-parse --show-toplevel)" \
    || setup_error "cannot find the repository root"
cd "${ROOT}" || setup_error "cannot cd to ${ROOT}"

TL=github.com/mikeschinkel/go-tealeaves
PUBLISHABLE=(teacolor teacrumbs teadiff teafields teagrid teaguide teahelp teahilite
    tealayout teamodal teanotify teapane teastatus teatext teatree teautils cmd/tlcli)
mapfile -t ALL_MODULES < <(find . -name go.mod -not -path './.endless/*' -not -path '*/node_modules/*' \
    | sed 's|^\./||; s|/go.mod$||' | sort)

# Requires name the tags in release-order.txt, which Mike makes after this
# lands. Until a tag is on origin, serve that module from a file proxy zipped
# from HEAD exactly as proxy.golang.org will zip the tag, so go.sum is checked
# against the hash the real tag will have. A tag already on origin comes from
# proxy.golang.org instead, so after tagging this checks the real thing.
scratch=$(mktemp -d) || setup_error "cannot make a scratch directory"
trap 'chmod -R u+w "${scratch}" 2>/dev/null; rm -rf "${scratch}"' EXIT
export GOMODCACHE="${scratch}/modcache" GOFLAGS=-modcacherw
export GOPROXY="file://${scratch}/proxy,https://proxy.golang.org"
export GONOSUMDB="${TL}"
# The zipper reads the main checkout's repository, where HEAD is main's: name
# this tree's commit, not HEAD.
repo="$(dirname "$(git rev-parse --path-format=absolute --git-common-dir)")"
rev="$(git rev-parse HEAD)" || setup_error "cannot resolve HEAD"
modzip="${scratch}/modzip"
(cd "${ENDLESS_VERIFY_DIR}/modzip" && go build -o "${modzip}" .) \
    || setup_error "cannot build modzip"
origin_tags=$(git ls-remote --tags origin 2>/dev/null) || setup_error "cannot list origin's tags"
declare -A PROPOSED=()
while read -r _tier module tag _rest; do
    PROPOSED[${module}]=${tag}
    if grep -q "refs/tags/${module}/${tag}$" <<<"${origin_tags}"; then
        echo "  ${module}/${tag} is on origin; using proxy.golang.org"
    else
        "${modzip}" "${scratch}/proxy" "${repo}" "${rev}" "${module}" "${TL}/${module}" "${tag}" \
            || setup_error "cannot zip ${module} ${tag}"
    fi
done < <(grep -v '^#' "${ENDLESS_VERIFY_DIR}/release-order.txt" | grep -v '^$')

# replaces prints one "old => new" line per replace directive in a go.mod
replaces() {
    go mod edit -json "$1/go.mod" | jq -r '.Replace // [] | .[] | "\(.Old.Path) => \(.New.Path)"'
}

GOBIN="${scratch}/bin" go install github.com/golangci/golangci-lint/v2/cmd/golangci-lint@v2.15.0 \
    || setup_error "cannot install golangci-lint v2.15.0"
lint="${scratch}/bin/golangci-lint"

section "Fail fast: every module vets, tests and lints against its requires (P4, baseline)"
for dir in "${ALL_MODULES[@]}"; do
    if out=$(cd "${dir}" && go vet ./... 2>&1 && go test -race ./... 2>&1); then
        report_pass "${dir}: go vet and go test -race pass with GOWORK=off"
    else
        report_fail "${dir}: go vet and go test -race pass with GOWORK=off" "exit 0" "${out}"
    fi
    if out=$(cd "${dir}" && "${lint}" run ./... 2>&1); then
        report_pass "${dir}: golangci-lint v2.15.0 reports no issues"
    else
        report_fail "${dir}: golangci-lint v2.15.0 reports no issues" "0 issues" "${out}"
    fi
done
if (( FAIL_COUNT > 0 )); then
    summary
fi

section "Publishable modules carry no replace (P1)"
for dir in "${PUBLISHABLE[@]}"; do
    assert_eq "${dir}/go.mod has no replace directive" "" "$(replaces "${dir}")"
done

section "Publishable modules require only published or proposed versions (P2)"
for dir in "${PUBLISHABLE[@]}"; do
    while read -r path version; do
        [[ -z "${path}" ]] && continue
        if [[ "${path}" == github.com/mikeschinkel/go-dt ]]; then
            newest=$(printf '%s\n%s\n' v0.6.1 "${version}" | sort -V | tail -n 1)
            assert_eq "${dir} requires go-dt ${version} (>= v0.6.1)" "${version}" "${newest}"
        fi
        module=${path#"${TL}/"}
        if [[ "${module}" != "${path}" && -n "${PROPOSED[${module}]:-}" \
            && "${PROPOSED[${module}]}" == "${version}" ]]; then
            report_pass "${dir} requires ${module} ${version}, the proposed tag"
        elif curl -sf -o /dev/null "https://proxy.golang.org/${path}/@v/${version}.info"; then
            report_pass "${dir} requires ${path#github.com/mikeschinkel/} ${version}, which is published"
        else
            report_fail "${dir} requires only published or proposed versions" \
                "${path} ${version} published or in release-order.txt" "unpublished"
        fi
    done < <(go mod edit -json "${dir}/go.mod" \
        | jq -r '.Require // [] | .[] | select(.Path | startswith("github.com/mikeschinkel/")) | "\(.Path) \(.Version)"')
done

section "Example modules replace every in-repo module they build against (P3, ED-1643)"
EXAMPLES=()
for dir in "${ALL_MODULES[@]}"; do
    [[ "${dir}" == */examples ]] && EXAMPLES+=("${dir}")
done
for dir in "${EXAMPLES[@]}"; do
    own=${dir%/examples}
    expected=$(go mod edit -json "${dir}/go.mod" \
        | jq -r --arg tl "${TL}/" '.Require // [] | .[] | select(.Path | startswith($tl)) | .Path' \
        | while read -r path; do
            module=${path#"${TL}/"}
            if [[ "${module}" == "${own}" ]]; then echo "${path} => ../"; else echo "${path} => ../../${module}"; fi
        done | sort)
    assert_eq "${dir} replaces each go-tealeaves module it requires, and nothing else" \
        "${expected}" "$(replaces "${dir}" | sort)"
    stray=$(go mod edit -json "${dir}/go.mod" \
        | jq -r --arg tl "${TL}/" '.Require // [] | .[] | select(.Path | startswith("github.com/mikeschinkel/") and (startswith($tl) | not)) | "\(.Path) \(.Version)"' \
        | while read -r path version; do
            curl -sf -o /dev/null "https://proxy.golang.org/${path}/@v/${version}.info" || echo "${path} ${version}"
        done)
    assert_eq "${dir} requires its out-of-repo modules at published versions" "" "${stray}"
    # With no proposed tag reachable, an example module still builds: it waits on no tag
    if out=$(cd "${dir}" && GOPROXY=https://proxy.golang.org GONOSUMDB= GOMODCACHE="${scratch}/modcache-public" \
        go mod tidy -diff 2>&1 && GOPROXY=https://proxy.golang.org GONOSUMDB= \
        GOMODCACHE="${scratch}/modcache-public" go vet ./... 2>&1); then
        report_pass "${dir} is tidy and vets against published modules alone"
    else
        report_fail "${dir} is tidy and vets against published modules alone" "exit 0" "${out}"
    fi
done

section "Every go.mod is tidy as CI sees it (P5)"
for dir in "${ALL_MODULES[@]}"; do
    if out=$(cd "${dir}" && go mod tidy -diff 2>&1); then
        report_pass "${dir}: go mod tidy -diff reports nothing"
    else
        report_fail "${dir}: go mod tidy -diff reports nothing" "no diff" "${out}"
    fi
done

section "go.work is not tracked (P7)"
assert_eq "git tracks neither go.work nor go.work.sum" "" "$(git ls-files go.work go.work.sum)"
assert_eq ".gitignore ignores go.work and go.work.sum" "go.work go.work.sum" \
    "$(git check-ignore go.work go.work.sum | tr '\n' ' ' | sed 's/ $//')"

section "just work writes a go.work over every module (P8)"
tree="${scratch}/tree"
mkdir -p "${tree}" && git archive HEAD | tar -x -C "${tree}" || setup_error "cannot export HEAD"
# A module just work has never heard of must still land in go.work
mkdir -p "${tree}/newmod" && printf 'module example.com/newmod\n\ngo 1.25.3\n' >"${tree}/newmod/go.mod"
if out=$(cd "${tree}" && GOWORK= just work 2>&1); then
    listed=$(cd "${tree}" && GOWORK="${tree}/go.work" go work edit -json | jq -r '.Use[].DiskPath' | sed 's|^\./||' | sort)
    expected=$(cd "${tree}" && find . -name go.mod -not -path './.endless/*' | sed 's|^\./||; s|/go.mod$||' | sort)
    assert_eq "go.work uses every directory holding a go.mod" "${expected}" "${listed}"
else
    report_fail "just work succeeds" "exit 0" "${out}"
fi

section "just build builds, without the deleted cmd/color-viewer (P17)"
justfile=$(cat justfile)
assert_not_contains "the justfile no longer names cmd/color-viewer" "color-viewer" "${justfile}"
if out=$(cd "${tree}" && rm -f go.work && just build 2>&1); then
    assert_eq "just build writes bin/tlcli" "yes" "$([[ -x "${tree}/bin/tlcli" ]] && echo yes || echo no)"
else
    report_fail "just build exits 0" "exit 0" "${out}"
fi

section "README and CONTRIBUTING document local development (P9)"
readme=$(cat README.md)
assert_contains "README has a Local Development section" "## Local Development" "${readme}"
assert_contains "README tells you to run just work" "just work" "${readme}"
assert_contains "README says why go.work is not committed" "\`go.work\` is not committed" "${readme}"
assert_contains "README explains GOWORK=off" "GOWORK=off" "${readme}"
assert_contains "CONTRIBUTING tells you to run just work" "just work" "$(cat CONTRIBUTING.md)"

section "test.yml runs without go.work, vets and tests every module, and checks tidiness (P10)"
testyml=$(cat .github/workflows/test.yml)
assert_contains "test.yml sets GOWORK off" "GOWORK: 'off'" "${testyml}"
assert_contains "test.yml finds every module from its go.mod" "find . -name go.mod" "${testyml}"
assert_contains "test.yml vets and tests each module" "go vet ./... && go test -race ./..." "${testyml}"
assert_contains "test.yml checks every go.mod is tidy" "go mod tidy -diff" "${testyml}"
assert_contains "test.yml lints every module" "golangci-lint run ./..." "${testyml}"

section "go-tealeaves carries Endless's harness (P11)"
for f in _harness.sh _guard.sh; do
    assert_eq ".endless/tasks/${f} is present" "yes" "$([[ -f .endless/tasks/${f} ]] && echo yes || echo no)"
done

section "go-pkgs baseline: Go 1.27 and golangci-lint v2.15.0"
for dir in "${ALL_MODULES[@]}"; do
    assert_eq "${dir}/go.mod says go 1.27.0 with no toolchain line" "1.27.0 " \
        "$(go mod edit -json "${dir}/go.mod" | jq -r '"\(.Go) \(.Toolchain // "")"')"
done
assert_contains "CI sets up Go 1.27" "GO_VERSION: '1.27'" "${testyml}"
assert_contains "CI pins golangci-lint v2.15.0" "golangci-lint@v2.15.0" "${testyml}"
assert_contains "just lint pins golangci-lint v2.15.0" "golangci-lint@v2.15.0" "${justfile}"
assert_contains "just lint covers every module" "for mod in {{gomods}}" \
    "$(sed -n '/^lint:/,/^$/p' justfile)"

section "cmd/tlcli's module path matches its tag prefix"
assert_eq "cmd/tlcli is module ${TL}/cmd/tlcli" "${TL}/cmd/tlcli" \
    "$(go mod edit -json cmd/tlcli/go.mod | jq -r '.Module.Path')"

section "Scope: the only Go changes outside examples are lint fixes (P13–P16)"
assert_eq "changed .go files outside examples are teagrid/filter.go and cmd/tlcli's" \
    "$(printf '%s\n' cmd/tlcli/cmd_audit.go cmd/tlcli/cmd_audit_examples.go cmd/tlcli/cmd_colors.go \
        cmd/tlcli/cmd_exports.go cmd/tlcli/cmd_models.go teagrid/filter.go)" \
    "$(git diff --name-only "$(git merge-base main HEAD)" HEAD -- '*.go' ':(exclude).endless' \
        ':(exclude)*/examples/*' ':(exclude)site/*')"

summary
