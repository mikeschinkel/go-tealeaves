## Decisions (Mike, 2026-10-26, in go-dt E-2431's session)

- **Q1, which replaces go: all of them (option C).** Not only go-dt's (A), nor every out-of-repo one (B), but in-repo replaces between publishable modules too, as go-dt E-2431 did. This makes go-tealeaves buildable by anyone and lets CI with GOWORK=off catch drift like the unpublished v0.7.0 require. Cost accepted: blocked until go-diffutils is published (E-2449), and in-repo requires must move to published tags, so tagging follows the dependency order.
- **Q2, go.work: untrack it and generate it with `just work` (option B).** A committed go.work makes local builds read the code on disk instead of the requires, which hides a wrong require; and the committed one is stale, listing cmd/color-viewer and cmd/jediterm-bug, which E-619 deleted. Generating it from the go.mod files present cannot go stale.
- The v0.7.0 requires were Mike's own, written ahead of a go-dt release that became v0.6.1; go-tealeaves requires v0.6.1.

## Evidence (scratch build, 2026-10-26)

In a scratch copy of go-tealeaves' HEAD, every go-dt replace dropped, every go-dt require set to v0.6.1, and a go.work over all modules plus go-dt's main (whose root Go code is identical to v0.6.1, with dtx at HEAD, which becomes dtx/v0.2.2) and a copy of go-diffutils' working tree: all 31 modules pass `go vet`. So go-tealeaves needs nothing from go-dt beyond v0.6.1.

## Decided without asking

- No Release workflow is added here; Mike tags go-tealeaves modules as he does today. endless E-2445 is building release checks that can serve this repo later.
- Every go-dt require becomes v0.6.1; tidy sets the indirect ones from minimum version selection.
- The unused appinfo replace in teamodal/examples is dropped with the rest; nothing imports appinfo.
- Uncommitted work in go-tealeaves' main checkout is E-2448's, not this task's.
