2026-11-07, from E-2440 ("Make every go-tealeaves module installable from its tags"):
E-2440 precedes this task. It added a `workflow_dispatch` form to the
hand-written `.github/workflows/test.yml` (a `module` dropdown and a `modules`
text field) so its `release.sh` could test each release tier on Actions. The
generated test.yml this task commits drops that form, and nothing needs it
once the generated `release.yml` exists, so let it go. Every go.mod is now
tidy with `GOWORK=off`, and the publishable modules carry no `replace`, so
`gomion repo setup` should no longer fail tidying them as it did in E-2454's
dry run.
