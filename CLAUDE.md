# go-tealeaves

A Go component library for Bubble Tea TUI applications.

## Project Structure

- **Component packages**: `teacrumbs/`, `teacolor/`, `teadiff/`, `teafields/`,
  `teagrid/`, `teaguide/`, `teahelp/`, `teahilite/`, `tealayout/`, `teamodal/`,
  `teanotify/`, `teapane/`, `teastatus/`, `teaterm/`, `teatext/`, `teatree/`, `teautils/`
- **Documentation site**: `site/` — Astro Starlight, docs at `site/src/content/docs/`
- **Examples**: `<module>/examples/` and `site/examples/` — each is an independent Go module
- **Multi-module workspace**: uses `go.work` (gitignored, generated locally by `just work`)

## Module Kinds and Their go.mod Rules (ED-1643, modifying ED-1639)

Decide a module's `go.mod` shape from what the module is for.

- **Publishable modules**: each `tea*` module and `cmd/tlcli`. Other people
  `go get` these, and Go ignores a dependency's `replace` lines. So they carry
  no `replace`, and every require names a published version. A change that
  needs a sibling's unreleased code waits for that sibling's tag.
- **Example modules**: `site/examples` and each `<module>/examples`. These
  exist only to prove the repo's own code still compiles. `site/examples`
  keeps every example published on the website compilable, so a reader never
  gets one that doesn't build. They are not apps and not packages anyone
  requires, so they don't wait on a tag. Each one replaces **every**
  go-tealeaves module in its build, direct or indirect (`teagrid =>
  ../../teagrid`, its own module `=> ../`). It requires only out-of-repo
  modules, such as go-dt and go-diffutils, at published versions.

This widens the go-pkgs CLAUDE.md exception, which allows one `replace`
pointing at the module tested, for go-tealeaves' example modules. CI runs
every module with `GOWORK=off`.

## Skills to Apply

When writing or reviewing Go code in this project, invoke these skills:

- `/go-house-rules` — ClearPath style, doterr errors, go-dt paths (mandatory for all Go code)
- `/go-bubbletea-tui-author` — Bubble Tea patterns and hard-won lessons (mandatory for component code)
- `/go-testing-assertion-author` — testing conventions (mandatory for test code)

When writing documentation:

- Match existing page structure in `site/src/content/docs/components/`
- Use MDX format with Starlight frontmatter
- Component docs should include: overview, props/fields, usage examples, related components

## Build & Test

- `just test` — run tests across all modules
- `just vet` — run go vet across all modules
- `just tidy` — go mod tidy across all modules and examples, with `GOWORK=off`
- `just lint` — golangci-lint across all modules
- `just work` — write a local `go.work` over every module
- `just serve` — dev server for docs site
- `just site-build` — production build of docs site
