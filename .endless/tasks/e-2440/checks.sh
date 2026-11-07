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
        out=$(cd "${dir}" && export GOPROXY=https://proxy.golang.org GONOSUMDB= \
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
    if ! out=$(cd "${tree}" && GOWORK= just work 2>&1); then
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
