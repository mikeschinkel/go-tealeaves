## Preconditions

- **dtx/v0.2.2 is published.** teautils requires go-dt/dtx directly and most modules reach it indirectly. dtx/v0.2.1 does not compile against go-dt v0.6.x, and v0.2.2 needs go-dt's main pushed to origin (E-2431's Release workflow is not there yet) and then the Release workflow run for dtx. Mike does both.
- **go-diffutils is published** (go-diffutils E-2449, which blocks this task).

## Approach

Apply go-dt E-2431's model to go-tealeaves. A **publishable module** is one a consumer can require: each tea* directory module and cmd/tlcli. A **test or example module** exists only to exercise one publishable module in the same commit: each `<module>/examples`, site/examples, and test/ if it has a go.mod.

1. **Publishable modules carry no replace.** Drop every replace in them: go-dt, dtx and appinfo (absolute and relative), go-diffutils, go-cliutil, and in-repo replaces of sibling modules. Each require names a published version: go-dt v0.6.1 or later, the dtx/appinfo tags that compile against it, go-diffutils' published tags, and for a sibling go-tealeaves module, its latest published tag when that compiles, otherwise the tag the release order below gives it. Then `GOWORK=off go mod tidy` in each.
2. **Test and example modules keep exactly one replace**, pointing at the module they exercise (`teafields/examples`: `teafields => ..`); every other require names a published version, tidied with GOWORK=off.
3. **Release order.** Where a publishable module needs a sibling's unreleased code, that sibling must be tagged first. Work out the order from the in-repo require graph, compare each module's exported API at its last tag against HEAD (apidiff, as in E-2431) and give Mike, before he tags, each module's proposed tag, its patch/minor reason under 0.X.Y, and the order to tag in. Requires on siblings that are not yet tagged are written for the proposed tags; the GOWORK=off checks in step 6 pass once Mike has tagged in that order.
4. **go.work.** Untrack the committed go.work and go.work.sum (`git rm --cached`; .gitignore already lists them) and add a `work` recipe to the justfile that writes a go.work over every directory holding a go.mod, as go-dt's does. Optionally it can include sibling go-pkgs checkouts for working on go-dt and go-tealeaves together.
5. **README/CONTRIBUTING** say local development needs `just work`, why go.work is not committed, and how to check a module the way CI does with GOWORK=off.
6. **CI.** Add .github/workflows/test.yml with GOWORK=off at workflow level: vet and test every module, and fail when any go.mod is not tidy (`go mod tidy -diff`).
7. **Verify suite** at `.endless/tasks/e-2440/verify.sh`, sourcing go-tealeaves' copy of Endless's `_harness.sh` and `_guard.sh` (copied unchanged, as go-dt did): no replace in any publishable module, one replace per test or example module, no require of an unpublished go-dt, every module tidy and vetting with GOWORK=off.
