#!/usr/bin/env bash
# ── DO NOT EDIT ─────────────────────────────────────────────────────
# Part of E-2440's verify.toml suite. Edit it only if you ARE E-2440.
#
# Prepares what the checks share: a file proxy serving the proposed tags,
# golangci-lint v2.15.0, and an exported copy of this commit's tree.
set -euo pipefail
source "${ENDLESS_VERIFY_DIR}/env.sh"

mkdir -p "${SCRATCH}"

# Requires name the tags in release-order.txt, which Mike makes after this
# lands. Until a tag is on origin, serve that module from a file proxy zipped
# from this commit exactly as proxy.golang.org will zip the tag, so go.sum is
# checked against the hash the real tag will have. A tag already on origin
# comes from proxy.golang.org instead, so after tagging this checks the real
# thing.
#
# The zipper reads the main checkout's repository, where HEAD is main's: name
# this tree's commit, not HEAD.
repo="$(dirname "$(git rev-parse --path-format=absolute --git-common-dir)")"
rev="$(git rev-parse HEAD)"
modzip="${SCRATCH}/modzip"
(cd "${ENDLESS_VERIFY_DIR}/modzip" && go build -o "${modzip}" .)
origin_tags=$(git ls-remote --tags origin)
for module in "${!PROPOSED[@]}"; do
    tag=${PROPOSED[${module}]}
    if grep -q "refs/tags/${module}/${tag}$" <<<"${origin_tags}"; then
        echo "${module}/${tag} is on origin; using proxy.golang.org"
    else
        "${modzip}" "${SCRATCH}/proxy" "${repo}" "${rev}" "${module}" "${TL}/${module}" "${tag}"
    fi
done

GOBIN="${SCRATCH}/bin" go install github.com/golangci/golangci-lint/v2/cmd/golangci-lint@v2.15.0

mkdir -p "${TREE}"
git archive "${rev}" | tar -x -C "${TREE}"
