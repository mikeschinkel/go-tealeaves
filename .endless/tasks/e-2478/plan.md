# Plan: adopt gomion's generated workflows in go-tealeaves

Blocked by E-2468: setup's go-minimum step can't tidy go-tealeaves' go.mod files until those modules are fixed.
1. Use a gomion build that includes E-2454's `gomion repo` commands.
2. In go-tealeaves, run `gomion repo setup`. It raises each go.mod below Go 1.27 and tidies it, then writes .github/workflows/test.yml and release.yml.
3. Run `gomion repo setup --check`; it must report the repo up to date.
4. Run each module's tests locally with GOWORK=off.
5. Commit the generated workflows and the raised go.mod/go.sum files together.
6. Hand-edit .github/workflows/deploy-docs.yml: move to actions/checkout@v7, oven-sh/setup-bun@v2, actions/upload-pages-artifact@v5 and actions/deploy-pages@v5, and change runs-on to ubuntu-26.04.

After the land: push, then read the annotations on the first Test run (`gh api repos/<owner>/<repo>/check-runs/<job id>/annotations` for each job), and on the next Release run once there is one. Each must show zero warnings and zero notices; any that remain are fixed in gomion's templates, not here.
