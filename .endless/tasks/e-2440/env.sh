# shellcheck shell=bash disable=SC2034  # sourced; its variables are used by setup.sh and checks.sh
# ── DO NOT EDIT ─────────────────────────────────────────────────────
# Part of E-2440's verify.toml suite. Edit it only if you ARE E-2440.
#
# Sourced by setup.sh and checks.sh: the environment every check runs in.

# Every module is checked as CI sees it: against its go.mod's requires, with
# no go.work. The worktree sits inside the main checkout, whose go.work would
# otherwise apply.
export GOWORK=off

TL=github.com/mikeschinkel/go-tealeaves
PUBLISHABLE=(teacolor teacrumbs teadiff teafields teagrid teaguide teahelp teahilite
    tealayout teamodal teanotify teapane teastatus teatext teatree teautils cmd/tlcli)

ROOT="$(git -C "${ENDLESS_VERIFY_DIR}" rev-parse --show-toplevel)" || exit 2
cd "${ROOT}" || exit 2
mapfile -t ALL_MODULES < <(find . -name go.mod -not -path './.endless/*' -not -path '*/node_modules/*' \
    | sed 's|^\./||; s|/go.mod$||' | sort)

# Scratch lives under the run's temp HOME, which setup, checks and teardown
# share and the runner discards. Its module cache is separate from yours,
# because it holds the proposed tags zipped from this commit, which must never
# reach a real cache.
SCRATCH="${HOME}/e-2440"
export GOMODCACHE="${SCRATCH}/modcache" GOFLAGS=-modcacherw
export GOPROXY="file://${SCRATCH}/proxy,https://proxy.golang.org"
export GONOSUMDB="${TL}"
LINT="${SCRATCH}/bin/golangci-lint"
TREE="${SCRATCH}/tree"

# PROPOSED maps each module to the tag release.json proposes for it
declare -A PROPOSED=()
while IFS=$'\t' read -r module tag; do
    PROPOSED[${module}]=${tag}
done < <(jq -r '.releases[] | [.module, .tag] | @tsv' "${ENDLESS_VERIFY_DIR}/release.json")
