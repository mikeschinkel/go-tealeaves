Questions to work through:
- Verbs: one command (`release`?) or several (`plan`/`check`/`tag`/`publish`, `bump`, `notes`)? What does each do on its own, so it is useful without the rest?
- Inputs: keep release.json as hand-written data, or work out tiers, next versions and the previous tag from go.mod files and git tags, and only hand-write the notes?
- Testing: dispatch test.yml on Actions as release.sh does, or run locally, or both?
- Proposed-tag checks: carry over the file-proxy zip that E-2440's suite uses to check a tag before it exists?
- Self-hosting: tlcli is a tier-0 module, so it runs from source (`go run ./cmd/tlcli`) when it releases itself.
- Boundary: what stays in tlcli, and what moves into a reusable package that gomion publishes (E-2347) or endless-go offers (E-2445)?
- Relation to E-2478, whose generated workflows will replace test.yml's module form.
