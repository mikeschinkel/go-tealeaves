gomion E-2454 added `gomion repo setup` and `gomion repo workflows`. They generate a repo's .github/workflows/test.yml and release.yml from the go.mod files git tracks, and raise every go directive below Go 1.27 to 1.27. The generated workflows follow go-dt's Release model:
- a module choice, with vX.Y.Z tags for root and <dir>/vX.Y.Z for nested modules;
- refusal of a wrong module path, a replace directive or an existing tag;
- GOWORK=off tests and per-module release notes, with .endless excluded from root's notes.

They also fix the model's gaps:
- root kept marked latest;
- Go pinned to 1.27, so GOEXPERIMENT=jsonv2 is no longer set;
- ubuntu-26.04 instead of ubuntu-latest;
- Node 24 action releases;
- no setup-go cache, which warned when there was no root go.sum.

Mike's rule is that Actions warnings and notices are removed wherever possible, never accepted as informational.

On 2026-10-28 Mike decided that E-2454 changes only gomion and files one task per go-pkgs project, so that each change to go-tealeaves is made by a session for go-tealeaves itself. This is that task. The generated files carry a do-not-edit header; regenerate them with gomion rather than editing them by hand.
go-tealeaves has no root module, so its Release workflow offers only the nested modules and marks each release latest. In E-2454's dry run, `gomion repo setup` couldn't tidy go-tealeaves' committed go.mod files. For example, teacrumbs replaces teautils but not the teacolor module teautils needs, and several go.mod files carry absolute replace paths into a home directory. E-2468 covers making the modules publishable, so this task is blocked by it. Until then only `gomion repo workflows` applies cleanly here.

go-tealeaves also has a hand-written .github/workflows/deploy-docs.yml that gomion doesn't generate. It targets Node 20 actions on ubuntu-latest (actions/checkout@v4, oven-sh/setup-bun@v1, actions/upload-pages-artifact@v3, actions/deploy-pages@v4), so it raises the same warnings and notices. The latest releases checked on 2026-10-28 are actions/checkout@v7, oven-sh/setup-bun@v2 (node24), actions/upload-pages-artifact@v5 (composite) and actions/deploy-pages@v5 (node24).
