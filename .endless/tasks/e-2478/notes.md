2026-11-07, from E-2440 ("Make every go-tealeaves module installable from its tags"):
E-2440 precedes this task. It added a `workflow_dispatch` form to the
hand-written `.github/workflows/test.yml` (a `module` dropdown and a `modules`
text field) so its `release.sh` could test each release tier on Actions. The
generated test.yml this task commits drops that form, and nothing needs it
once the generated `release.yml` exists, so let it go.
Superseded 2026-11-29: gomion E-2347 (Mike's answer to its Q5) has the
generated test.yml take a `modules` input of its own and the generated
release.yml's gate require a passing run that included the module released.
So the generated test.yml replaces E-2440's form with that input rather than
dropping it, and this task should adopt the workflows only after E-2347
changes the generator. Every go.mod is now
tidy with `GOWORK=off`, and the publishable modules carry no `replace`, so
`gomion repo setup` should no longer fail tidying them as it did in E-2454's
dry run.



2026-11-29, Node.js 20 deprecation warning:
go-tealeaves' Actions runs now show "Node.js 20 is deprecated ... actions/checkout@v4, actions/setup-go@v5 ... forced to run on Node.js 24". It is a warning only. go-tealeaves' hand-written workflows pin `actions/checkout@v4` and `actions/setup-go@v5`; gomion's generator (`gompkg`'s repo setup workflows, since E-2454) writes `actions/checkout@v7` and `actions/setup-go@v7`, so adopting the generated workflows clears it here. The other go-pkgs repos still pin `@v4`/`@v5` (bubble-table pins `setup-go@v4`) and show the same warning; only go-diffutils and go-gitutil use the generated `@v7` pins. No task covers those other repos yet.
