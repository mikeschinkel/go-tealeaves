go-tealeaves publishes 17 modules (each `tea*` and `cmd/tlcli`) that require one another at published tags, in dependency tiers 0–4. E-2440 handles its one release with `.endless/tasks/e-2440/release.sh` and `release.json`:
- release.json holds each module's tier, tag, previous tag and release notes.
- release.sh pushes main behind a `[skip ci]` commit. Then, tier by tier, it tests the tier on GitHub Actions through test.yml's module form, creates each tag with `gh release create`, and polls proxy.golang.org until every tag in the tier is served. At the end it tests every module and deploys the docs.
- Its suite checks the proposed tags before they exist by zipping them from the commit into a file GOPROXY.

The tiers and tags are entered by hand, the script is bash, and the process lives in a task directory.

The general problem, releasing any of Mike's multi-module Go repos, is spread over gomion E-2347 (and E-2212, E-2434) and endless E-2445 (`endless-go gomod release-check`). Mike suggested solving the subset Tea Leaves needs first, as a tlcli command that could later delegate to a reusable package from gomion, instead of solving every repo's release at once.
