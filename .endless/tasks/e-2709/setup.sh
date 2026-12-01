#!/usr/bin/env bash
# Serves every unpublished tag release.json proposes from a file proxy
# zipped from this commit, exactly as proxy.golang.org will zip the real tag,
# so tier 3 and 4 modules (teatree, tealayout, teapane) build with
# GOWORK=off and their go.sum is checked against the hash each tag will have.
# It reuses E-2440's modzip tool, which zips a module the way the proxy does.
set -euo pipefail

TL=github.com/mikeschinkel/go-tealeaves
root="$(git rev-parse --show-toplevel)"
repo="$(dirname "$(git rev-parse --path-format=absolute --git-common-dir)")"
rev="$(git rev-parse HEAD)"
scratch="${HOME}/e-2709"
mkdir -p "${scratch}"

(cd "${root}/.endless/tasks/e-2440/modzip" && go build -o "${scratch}/modzip" .)
jq -r '.releases[] | [.module, .tag] | @tsv' "${root}/.endless/tasks/e-2440/release.json" |
    while IFS=$'\t' read -r module tag; do
        if curl -sf -o /dev/null "https://proxy.golang.org/${TL}/${module}/@v/${tag}.info"; then
            continue
        fi
        "${scratch}/modzip" "${scratch}/proxy" "${repo}" "${rev}" "${module}" "${TL}/${module}" "${tag}"
    done
