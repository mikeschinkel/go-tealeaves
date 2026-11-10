# How to work this brainstorm

Ask Mike these questions in prose in the chat, with the options, pros and cons and your recommendation as written here. Don't use the AskUserQuestion tool.

# Open questions

Terms used below:
- **Publishable module**: each `tea*` module and `cmd/tlcli`, the modules other people `go get` (go-tealeaves CLAUDE.md, ED-1643).
- **Tier**: a group of publishable modules whose in-repo requires are all in lower tiers, so a tier can be tagged once every lower tier's tags are served by proxy.golang.org. E-2440 released tiers 0–4.
- **Proposed tag**: a tag named in the release data that does not exist yet.
- **Release data**: what release.sh reads today from `release.json`: each module's tier, tag, previous tag, and release notes.

---

## Q1. What command shape?

| Option | Pros | Cons |
|---|---|---|
| **A. One command** that does everything release.sh does: push, test, tag, poll, deploy docs | One thing to run and remember. | No way to run only one step, such as checking proposed tags before you're ready to publish, without flags that turn steps off. |
| **B. Separate commands, one per step**: one that prints the tiers, tags and notes it would publish; one that checks the proposed tags build and are tidy; one that publishes | Each step is useful alone. The check can run in a verify suite or CI without publishing anything. | More top-level commands in a CLI whose other commands (`audit`, `colors`, `exports`, `models`) serve component users, not the maintainer. |
| **C. B's commands under one group command** (`tlcli <group> <step>`) | The same separate steps, kept apart from the user-facing commands in `tlcli --help`. | tlcli uses the standard `flag` package, which has no subcommand groups, so it needs its own dispatch. |

Recommendation: **C**. The separate check step is what a verify suite needs, and the group keeps maintainer commands apart from user ones. The group name and step names are left open, as Mike asked.

## Q2. Where do tiers and next versions come from?

| Option | Pros | Cons |
|---|---|---|
| **A. Hand-written release data, as in release.json today** | Every tag is exactly what someone wrote. | Tiers and previous tags are typed by hand and can disagree with the go.mod files and git tags. release.sh's suite only catches some of that. |
| **B. Computed**: tiers from the go.mod require graph, the previous tag from git tags, and the next version proposed by the same rule as E-2445's `next-version`. The release data holds only the notes plus any version you override | Nothing that can be derived is typed. A new module joins the right tier automatically. | A computed version can differ from what you intended unless you override it. |
| **C. Computed as in B, plus draft notes from each module's commits since its previous tag** (excluding `.endless`), for you to edit | Notes start from what actually changed. | Draft notes from commit subjects need rewriting into release-note voice. Unedited, they would publish commit-speak. |

Recommendation: **B**. Draft notes (C) can be added later without changing the data format.

## Q3. What format holds the release data?

Mike recalls an earlier agreement to have a `release.toml`, postponed until it was needed. No task, decision, repo file or surviving transcript records it (searched 2026-11-09).

| Option | Pros | Cons |
|---|---|---|
| **JSON, as release.json is today** | release.sh and its checks already read it, with `jq`. | Release notes are multi-line text, which JSON has to hold as arrays of lines or escaped strings. |
| **TOML (`release.toml`)** | Multi-line strings for notes. Same format as verify.toml. | release.json's E-2440 data must be converted. Shell scripts can't read it without an extra tool (`yq` reads TOML, `jq` doesn't). |

Recommendation: **TOML**, since a Go command replaces the shell script's need for `jq`.

## Q4. Where do the tests run before each tier is tagged?

| Option | Pros | Cons |
|---|---|---|
| **A. GitHub Actions**, dispatching test.yml with its module form, as release.sh does | Tests run where CI runs, as Mike asked for E-2440. | It depends on test.yml keeping its `modules` input. E-2478's generated workflows will replace test.yml, so they must keep that input or this breaks. |
| **B. Locally**, with `GOWORK=off` and the proposed tags served from a file proxy | No dependency on a workflow's inputs. Works offline and before pushing. | Runs on the maintainer's machine and toolchain, not CI's. |
| **C. Either, chosen by a flag** | Each case covered. | Two code paths to keep equivalent. |

Recommendation: **A**, recording the `modules` input as a requirement on E-2478.

## Q5. Where does the logic live, relative to gomion and endless-go?

| Option | Pros | Cons |
|---|---|---|
| **A. All in tlcli** | Ships on go-tealeaves' own schedule. | When gomion (E-2347) builds the general version, this code is rewritten or duplicated. |
| **B. tlcli calls `endless-go gomod` commands (E-2445)** for next-version and release-check | Reuses checks that are already being built. | tlcli then needs endless-go installed. That's fine for Mike, but tlcli is a published tool other people install. |
| **C. In a package inside go-tealeaves, with a small surface gomion could later take over**, and tlcli as a thin command over it | tlcli stays self-contained, and moving the code later is a lift, not a rewrite. | Designing that surface now is guesswork about gomion's needs, since E-2347 has no plan. |

Recommendation: **A** now. Revisit when E-2347 has a plan.

## Q6. Should this live in tlcli at all?

| Option | Pros | Cons |
|---|---|---|
| **A. In tlcli** (Mike's suggestion) | One CLI for the repo. Users can see how releases are made. | tlcli is a published tier-0 module. Its tag then moves whenever the release tooling changes, and its users install `gh` and git interactions they never use. |
| **B. A separate unpublished module in the repo** (for example `cmd/<name>`, run with `go run`), with no tag | Release tooling changes never force a tlcli release. | Not installable with `go install`. Another module for `just work` and CI. |

Recommendation: **A**, as Mike proposed. The tag churn is small, and it could move later if it gets in the way.

## Q7. How does it talk to GitHub?

| Option | Pros | Cons |
|---|---|---|
| **Run `gh`**, as release.sh does | Uses the keychain login Mike chose for release.sh (it unsets the token variables). | Needs `gh` installed and logged in. |
| **GitHub's REST API from Go** | No external tool. | Needs a token in the environment, which Mike moved away from for releases. |

Recommendation: **run `gh`**.
