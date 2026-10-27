---
recipe: "commit-and-tag"
status: pending
---

## Criteria Referenced
| ID  | Criterion |
|-----|-----------|
| C1  | Every module with changes since its last tag has a new commit and tag (module = any dir with go.mod; root = everything else) |
| C2  | No uncommitted changes remain after all commits (git status is clean) |
| C3  | All tags follow correct SemVer format: module/vX.Y.Z or vX.Y.Z for root |
| C4  | Breaking changes → minor version bump; non-breaking → patch bump (verified against change analyst report) |
| C5  | Each commit contains files from exactly one module (or root only) |
| C6  | Modules committed in dependency order (dependencies before dependents) |
| C7  | Root non-module files committed and tagged separately from modules |
| C8  | No files pushed to remote |
| C9  | New version strictly greater than previous tag for that module (monotonicity) |
| C10 | When minor is incremented (breaking), patch must be exactly 0 |

### 2026-04-16

Recommendation from analyst-tealeaves: Document the consolidated examples submodule pattern explicitly in the recipe. Consolidating per-module example directories (e.g. teadiff/examples/, teagrid/examples/) into a single examples submodule recurs across ~10+ modules, is always a NON-BREAKING change, and always warrants a patch bump. Analysts should not reason about it from scratch each run — add a standing rule: "Consolidation of per-module example directories into a single examples submodule = NON-BREAKING, patch bump."
Source: post-mortem (analyst-tealeaves)

Recommendation from analyst-tealeaves: Clarify treatment of testdata/*.golden files. Add an explicit rule: golden test snapshots (testdata/*.golden) are test artifacts, never part of the exported API, and are always NON-BREAKING regardless of content changes.
Source: post-mortem (analyst-tealeaves)

Recommendation from analyst-tealeaves: Clarify deleted modules. The recipe should state: "List deleted modules as informational — no new tags needed. Do not classify deletions as changes requiring a release commit. Verify with: `git tag --list '*/v*'` vs current go.mod directories."
Source: post-mortem (analyst-tealeaves)

Recommendation from analyst-tealeaves: Add a classification rule for re-enabled disabled tests. Removing a `//go:build ignore` build tag (re-enabling a previously disabled test file) is NON-BREAKING — it activates tests but does not change the exported API. Add as a standing rule in the analyst instructions.
Source: post-mortem (analyst-tealeaves)

Recommendation from analyst-tealeaves: Scope `git status --short` per module to reduce noise. Rather than one global `git status --short`, the recipe should recommend: `git status --short -- <module>/` for each module in turn. This makes it easier to verify each module's changes in isolation without being overwhelmed by unrelated entries from other modules.
Source: post-mortem (analyst-tealeaves)

Recommendation from analyst-tealeaves: Remove the inconsistent `..HEAD` diff form from the recipe preamble. The preamble uses `git diff <tag>..HEAD -- <module>/` (committed history only) while the correct step uses `git diff <last-tag> -- <module>/` (working-tree form). The `..HEAD` form should be removed entirely to avoid confusion — always use the working-tree diff form.
Source: post-mortem (analyst-tealeaves)

Recommendation from analyst-tealeaves: Mention go.work and go.work.sum scope explicitly. Add a note to the root-commit section: "go.work and go.work.sum are workspace-level files and always belong to the root commit, never to any module commit."
Source: post-mortem (analyst-tealeaves)

Recommendation from releaser-tealeaves: Make root FILES TO STAGE exhaustive or use a wildcard rule. The root section's list of files to stage omitted test/PLAN.md, causing it to be skipped until the amend pass. Either enumerate all expected root files explicitly before starting, or add a standing rule: "Stage all changed files NOT inside any module directory (i.e. no go.mod ancestor)." This prevents silent omissions.
Source: post-mortem (releaser-tealeaves)

Recommendation from releaser-tealeaves: Verify FILES TO STAGE against actual git status before finalizing the release plan. The manager or analyst should run `git status --short` immediately before distributing the release plan, then remove from the staged-files list any entries that are already clean. Stale entries in the plan cause confusion and wasted retry loops.
Source: post-mortem (releaser-tealeaves)

Recommendation from releaser-tealeaves: Note that git rename detection is expected when consolidating go.mod/go.sum files. When multiple example submodule go.mod/go.sum files are consolidated, git may report `R` (rename) entries rather than `D` + `A` pairs. Add a note to the recipe: "Rename entries in git status are expected during example-consolidation commits and should not be treated as anomalies."
Source: post-mortem (releaser-tealeaves)

Recommendation from releaser-tealeaves: Make the amend+retag flow a standing rule. After all module commits are complete, the recipe should require: "Run `git status --short` and verify zero remaining changes before tagging root. If any root files remain unstaged, add them with `git add`, amend the root commit with `git commit --amend --no-edit`, then delete and recreate the root tag pointing to the amended commit."
Source: post-mortem (releaser-tealeaves)

Recommendation from rel-eval-tealeaves: Clarify module scope with respect to nested examples sub-modules (C1, C5). Every component-module commit bundled parent-module files together with files from nested examples sub-modules (which also contain go.mod files). Under the strict C1 definition this is a C5 violation. The recipe must choose one of: (a) explicitly carve out nested examples sub-modules from the atomicity rule ("examples sub-modules nested within a parent module directory are treated as part of the parent module for commit-and-tag purposes"), or (b) require examples sub-modules to be pre-committed in a setup commit before the release pass begins. Leaving this ambiguous forces the evaluator to make a judgement call each run.
Source: post-mortem (rel-eval-tealeaves)

Recommendation from rel-eval-tealeaves: Require the change analyst report to be forwarded to the evaluator before verification begins (C4). The recipe currently says C4 is "verified against the change analyst classification report," but the report was not sent to the evaluator this run. Add a step: "Manager forwards the analyst classification report to the evaluator as part of the verify instruction." Without it, the evaluator must fall back on heuristics (commit message `!` markers) instead of authoritative data.
Source: post-mortem (rel-eval-tealeaves)

Recommendation from rel-eval-tealeaves: Define the baseline for new modules with no prior tag (C1, C9). The criterion "every module with changes since its last tag" is undefined for a first-ever release of a module. Add a rule: "For modules with no prior tag, the baseline is the initial commit that introduced the module directory. The first release tag must be v0.1.0."
Source: post-mortem (rel-eval-tealeaves)

Recommendation from rel-eval-tealeaves: Add a tag object-type check. The recipe does not specify whether tags should be lightweight or annotated, and the evaluator has no guidance on what to verify. Add: "All release tags must be [lightweight / annotated — pick one and document it]. Evaluator verifies with: `git cat-file -t <tag>` (lightweight → returns `commit`; annotated → returns `tag`)."
Source: post-mortem (rel-eval-tealeaves)

Recommendation from rel-eval-tealeaves: Split C8 (no push) into two sub-checks (C8a and C8b). Commits and tags are pushed independently in git. The current C8 only covers commits. Add C8b: "Tags were not pushed to remote — verify with `git ls-remote --tags origin` and confirm no new release tags appear there." This prevents a partial push (tags only, or commits only) from slipping through.
Source: post-mortem (rel-eval-tealeaves)
