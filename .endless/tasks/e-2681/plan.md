# Plan: rename teacrumbs SetSize to WithSize and release it

## Approach

1. Copy the teacrumbs rename from branch `task/2642` (commit 8f03f02):
   `teacrumbs/model.go`, `doc.go`, `model_test.go`, `golden_test.go`,
   `render_test.go`, `site/src/content/docs/components/breadcrumb-nav.mdx` and
   `site/examples/breadcrumb-nav/compile_test.go`. Reseed the MDX source hashes
   with `bin/tlcli audit examples --fix`.
2. Change main's `tealayout/stack_layout_model.go` to call `m.crumbs.WithSize`
   in its two call sites. Leave tealayout's `teacrumbs v0.2.3` require alone;
   E-2642 raises it to v0.3.0 after the tag.
3. Add `scripts/release.sh` and a `release` recipe in the justfile:

       just release <module> [--version major|minor|patch] [--description <file>] [--dry-run]

   - `--version` defaults to `minor`; `--description` names a file whose text
     becomes the release description; `--dry-run` prints what it would
     dispatch and stops. The recipe uses just's `[arg(..., long=...)]`
     attribute (just 1.46 verified).
   - The script takes the latest `<module>/vX.Y.Z` tag from the remote, bumps
     it, prints the latest tag, the new tag and main's commit, asks for
     confirmation, dispatches `release.yml` with `module`, `version` and
     `description`, then watches the run and prints the new tag.
   - It runs `gh` with an emptied environment (HOME, PATH, USER, TERM only),
     so no GH_TOKEN or GITHUB_TOKEN overrides the keychain credentials.
   - It escapes `\ " ` $` in the description, because the generated
     `release.yml` pastes it into `echo "..."`.
   - Model: go-testutil's `.endless/tasks/e-2674/release.sh`; written to work
     in any repo, so gomion's generator can adopt it later.
4. After the land: `just release teacrumbs --version minor --description <file>`
   tags `teacrumbs/v0.3.0`.

## Decided

- Version: v0.3.0, a minor bump, because removing SetSize breaks callers.
- SetSize is removed, not kept as a deprecated alias.
- Main need not build without go.work between this land and E-2642's land:
  main's tealayout calls WithSize while requiring teacrumbs v0.2.3 until
  E-2642 raises the require. CI on main fails for tealayout in that window.
- The release recipe and script are folded into this task.
