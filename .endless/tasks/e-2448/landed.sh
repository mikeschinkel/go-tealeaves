#!/bin/sh
# ── DO NOT EDIT ─────────────────────────────────────────────────────
# This suite belongs to E-2448 and records what was true when E-2448
# landed. Edit it only if you ARE E-2448. If your change breaks an
# assertion here, leave it alone.
#
# Proves main's uncommitted work is preserved on wip/E-2448, the kept
# files landed byte-identical to it, the dropped teautils/go.mod change
# did not, no Go module's contents change, and Endless's per-worktree
# files are ignored. Runs from the repo root of the worktree under test.
#
# Not checked: module builds and tests. Main's suite was red before this
# task and the branch changes no Go file; E-2440 fixes it.

n=0
fails=0
ok() { n=$((n + 1)); echo "ok $n - $1"; }
not_ok() { n=$((n + 1)); fails=$((fails + 1)); echo "not ok $n - $1"; }
check() { desc=$1; shift; if "$@" >/dev/null 2>&1; then ok "$desc"; else not_ok "$desc"; fi; }
same() { desc=$1; if [ "$2" = "$3" ]; then ok "$desc"; else not_ok "$desc"; fi; }

cd "$(git rev-parse --show-toplevel)" || { echo "Bail out! not in a git repo"; exit 2; }

SNAP=wip/E-2448
KEPT=".h2/recommendations/commit-and-tag-tealeaves.md docs/research-2026-06-23-bubble-tea-notes-editor.md docs/text-editor-prompt.md"
DROPPED=teautils/go.mod

echo "TAP version 13"

# Fail fast: without the snapshot nothing else means anything.
if ! git rev-parse --verify --quiet "$SNAP^{commit}" >/dev/null; then
    echo "not ok 1 - snapshot branch $SNAP exists"
    echo "1..1"
    exit 1
fi
ok "snapshot branch $SNAP exists"
BASE=$(git merge-base HEAD main) || { echo "Bail out! no merge-base with main"; exit 2; }

same "snapshot is one commit on main's HEAD at filing" \
    1da26583b4bbc845f096d9209c5bae5112fa1cd0 "$(git rev-parse "$SNAP^")"
same "snapshot commit message" \
    "WIP snapshot of main working tree" "$(git log -1 --format=%s "$SNAP")"
same "snapshot changes exactly main's four uncommitted files" \
    "$(printf '%s\n' $KEPT $DROPPED | sort)" "$(git diff --name-only "$SNAP^" "$SNAP" | sort)"

for f in $KEPT; do
    same "$f landed byte-identical to the snapshot" \
        "$(git rev-parse "$SNAP:$f")" "$(git rev-parse "HEAD:$f" 2>/dev/null)"
done

check "snapshot's $DROPPED differs from its base (the drop was a real choice)" \
    sh -c "! git diff --quiet '$SNAP^' '$SNAP' -- $DROPPED"
same "branch leaves $DROPPED as main has it" \
    "" "$(git diff --name-only "$BASE" HEAD -- $DROPPED)"
same "only docs/, .h2/, .endless/ and .gitignore change (no Go module)" \
    "" "$(git diff --name-only "$BASE" HEAD | grep -v -E '^(docs/|\.h2/|\.endless/|\.gitignore$)')"

for p in .endless/worktrees/e-0/x .endless/worktree.json .endless/worktree.lock .endless/tmp/x .endless/logs/x; do
    check "$p is ignored" git check-ignore -q --no-index "$p"
done

echo "1..$n"
[ "$fails" -eq 0 ]
