# Plan: make go-tealeaves modules publishable

## Approach

1. **Publish the five versions main requires but nobody tagged**, by hand,
   in dependency order, each on main's current commit:
   teacolor/v0.1.1, then teautils/v0.5.4, then teacrumbs/v0.2.3 and
   teafields/v0.2.2, then tealayout/v0.2.2. Before each tag, run
   `GOWORK=off go mod tidy -diff` and `GOWORK=off go build ./...` in that
   module; push each tag before checking the next module. Each is the next
   patch after the module's latest tag, and no exported name was removed
   since that tag. No GitHub release is made for them.
2. **Add a root module**, `github.com/mikeschinkel/go-tealeaves`, so a root
   tag names a real module: it versions the root files (justfile, LICENSE,
   README.md, ...) and records which module versions are compatible, so
   "tealeaves vX.Y.Z" means one set of tea* module versions.
   - `go.mod`: `go 1.27.0`, requiring every publishable tea* module at the
     versions on main.
   - `tealeaves.go`: package `tealeaves`, with a doc comment saying what the
     root module is for, and a blank import of one package from each tea*
     module, so `go mod tidy` keeps the requires.
   - Delete `test/main_test.go`: it has no go.mod of its own, so the root
     module would own it, and it does not compile (`h` declared and not
     used). `test/PLAN.md` and `test/HANDOFF_V1_TESTS.md` stay.
   - `just work`, CI's test and tidy jobs, and verify's tidy rows find the
     root go.mod by themselves; confirm they include it.
3. Confirm every publishable module, the root included, passes
   `GOWORK=off go mod tidy -diff` on main.

## Decided

- Hand-tagging is fine here: the Release workflow's value is the GitHub
  release, and these tags clean up existing disarray (Mike, 2026-11-26).
- Root tags v0.1.0–v0.5.2 stay as they are. The next root tag is E-2642's
  v0.6.0, the first one with a root go.mod; this task makes no root tag.
- cmd/tlcli is not required by the root module: it is a command, and a
  package cannot import a main package.
- A root major version of 2 or more needs the module path
  `github.com/mikeschinkel/go-tealeaves/v2`; nothing here goes past v0.
