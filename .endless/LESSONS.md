# Lessons Learned

A capture log of corrections, newest last. Entries are appended by
`endless lesson write`, which commits this file on the main checkout as it
writes — so recording a lesson never waits on a task landing, and never
dirties a worktree.

## Format

```
### [YYYY-MM-DD] One-line summary
<the lesson — what went wrong, why, and the rule that replaces it>
- **Project**: <project>
```

---

## Entries

### [2026-10-27] A task's verify suite is a verify.toml (an sh check running a self-contained TAP script) unless there is a substantive reason it must be a verify.sh on the shared harness
In E-2448 the spawn handoff said to write verify.sh sourcing .endless/tasks/_harness.sh, and go-tealeaves had no harness, so I copied _harness.sh/_guard.sh in and filed it as grown work. Mike corrected: Endless moved to verify.toml because verify.sh needed support scripts copied into every repo. go-dt E-2375 and go-cfgstore E-2206 show the pattern: verify.toml with one [[check]] runner=sh, format=tap, command running a landed.sh next to it. Prefer it even when a handoff template names verify.sh.
- **Project**: go-tealeaves

### [2026-10-27] A land-or-drop-main task copies main's changes, so main must be cleared before worktree land, not after
In E-2448 the snapshot was copied onto wip/E-2448 (the session may not write to main), and I handed Mike a clear-main command to run after landing. worktree land refuses while main has uncommitted user changes, so it failed. Hand the clear command as a guarded pre-land step: git diff --quiet wip/<id> -- <paths> (proves main matches the snapshot), then git rm -qf the new files / git restore the dropped ones, then endless worktree land.
- **Project**: go-tealeaves

### [2026-10-27] Never run go build ./... against another checkout to get a baseline: in a single-main module it writes a binary into that tree
In E-2448 a read-only baseline loop over main's modules ran go build ./... in cmd/tlcli, which saved a tlcli binary into main's checkout, breaking the task's no-writes-to-main exclusion. Use go build -o /dev/null ./... (or go vet only) for baselines.
- **Project**: go-tealeaves

### [2026-10-27] Build Go binaries into bin/, never the repo root: go build -o bin/<name> ./path/to/cmd
Migrated from go-tealeaves auto-memory (memory is off for go-pkgs). A binary built at the repo root pollutes the working tree; bin/ is the project's build output directory.
- **Project**: go-tealeaves

### [2026-10-27] Do not add Co-Authored-By trailers to git commits
Migrated from go-tealeaves auto-memory. Mike does not want AI attribution in commit messages; this takes precedence over any harness reminder that suggests the trailer.
- **Project**: go-tealeaves

### [2026-10-27] When replacing hardcoded hex colors, map to an existing named color constant unless the exact shade is significant
Migrated from go-tealeaves auto-memory. Most hex values in example/demo code are arbitrary ('some cyan'); minting a constant for each bloats the palette with near-duplicates. Add a new constant only for a color with real semantic meaning (brand, accessibility-tested shade, design token).
- **Project**: go-tealeaves

### [2026-10-27] teautils types are not tea.Models: group them as Foundations on the site, not Components
Migrated from go-tealeaves auto-memory. teautils provides helpers (key registry, palette, etc.), not Bubble Tea models; teahelp's HelpVisorModel is a separate module and is a full tea.Model.
- **Project**: go-tealeaves

### [2026-10-27] Component doc pages follow one template: an info line with Module, Type and Install, then Quick Example, Features, API Reference
Migrated from go-tealeaves auto-memory. Match existing pages in site/src/content/docs/components/.
- **Project**: go-tealeaves

### [2026-10-27] The docs site builds with Bun (cd site && bun run build), not npm; on arm64 run npm install --force once for rollup's platform binary, then use bun
Migrated from go-tealeaves auto-memory.
- **Project**: go-tealeaves

### [2026-10-27] No nested <a> tags in Astro components: browsers break the DOM structure
Migrated from go-tealeaves auto-memory. A card that is itself a link cannot contain another link.
- **Project**: go-tealeaves

### [2026-10-27] No inline <script> in MDX pages: put client-side JS in a separate Astro component
Migrated from go-tealeaves auto-memory. CompFilter and SysFilter on the home page are the pattern.
- **Project**: go-tealeaves

### [2026-10-27] Site SVG icons use cyan stroke #67e8f9, stroke-width 2, fill none
Migrated from go-tealeaves auto-memory. Keeps the 16 component icons visually consistent.
- **Project**: go-tealeaves

### [2026-10-27] PageTitle's iconMap is keyed by page slug, not module name
Migrated from go-tealeaves auto-memory. Keying by module name left component pages without icons; renaming a page slug means updating its iconMap key.
- **Project**: go-tealeaves

### [2026-10-27] GitHub Pages for the site must have Source set to GitHub Actions
Migrated from go-tealeaves auto-memory. With the default Jekyll source, Pages runs a failing Jekyll build alongside the Astro workflow.
- **Project**: go-tealeaves

### [2026-10-27] go-tealeaves type renames ship without deprecated aliases; Go has no generic type aliases anyway
Migrated from go-tealeaves auto-memory. ConfirmModel, GridModel, StatusBarModel, TreeModel[T] and TextSnipModel renames removed the old names outright (and teagrid's deprecated New()); TreeModel[T] could not have had an alias.
- **Project**: go-tealeaves

### [2026-10-31] site/examples exists only to keep the website's examples compiling
In go-tealeaves E-2440, I treated site/examples like a consumer app and had it require every module at a published or proposed tag, with no replace. That coupled docs CI to tagging. Mike corrected this: site/examples exists only to ensure the examples published on the website are maintained and compile, so a reader never gets one that doesn't build. It is not an app and not a reusable package. Decide its go.mod shape, and that of similar check-only modules, from that purpose: it should compile against the code the site documents, not against a release.
- **Project**: go-tealeaves

### [2026-11-07] Mike tagging by hand and running a Release workflow are the same thing for now
In go-tealeaves E-2440, I flagged a conflict between the plan (Mike tags by hand, no Release workflow added) and go-pkgs CLAUDE.md (tags come from the repo's generated Release workflow). Mike said that, currently, him tagging by hand and running the Release workflow mean one and the same thing. Don't raise those two as conflicting while that holds.
- **Project**: go-tealeaves

### [2026-11-07] Task verification uses verify.toml; the shell harness is deprecated
While reconciling E-2440 (go-tealeaves), I had copied Endless's .endless/tasks/_harness.sh, _guard.sh and CLAUDE.md into the repo because the plan's P11 asked for the harness, and I wrote the task's suite as verify.sh. Mike said the harness and its rules file are deprecated: all task verification moving forward uses verify.toml. Write a task's checks as verify.toml, and don't copy the shell harness into a repo, even when an older plan item asks for it.
- **Project**: go-tealeaves

### [2026-11-07] Review what I write before handing it over; don't ask Mike to skim it
On E-2440 (go-tealeaves) I wrote release notes for 17 module tags and asked Mike to skim them before releasing. Mike said he assumed I would do that review: the work is too complex for him to take in without the context I have, and building that context would take time he wants to avoid. So I check every claim in content I generate (here, each note against the git history and the published versions) and report what I verified, instead of handing the review to him.
- **Project**: go-tealeaves

### [2026-11-07] Search existing tasks before proposing new ones
On E-2440 (go-tealeaves), when Mike asked about splitting the task into archetype tasks, I proposed four tasks without first searching for existing ones. Mike asked whether I had searched endless and gomion first. I hadn't, and a search found that most of the ground was already covered: go-tealeaves E-2468 and E-2478, gomion E-2347/E-2212/E-2434, endless E-2445 and E-2326, and go-dt E-2499. Before proposing a new task, search with endless task search --all --plan in this project and in the related ones (endless and gomion for tooling and process, go-dt for go-pkgs archetypes), and build the proposal around what already exists.
- **Project**: go-tealeaves

### [2026-11-09] Don't fix a proposed command's verb before it's designed
While proposing a follow-up task for a tlcli command that would take over E-2440's release.sh, I named it `tlcli release`. Mike had me file it as a brainstorm instead, because 'release' as the verb, or the set of verbs, is not a foregone conclusion. When proposing a new CLI command whose shape isn't settled, describe what it would do and leave the name and verbs open, or file it as a brainstorm.
- **Project**: go-tealeaves

### [2026-11-26] Waiting on another task is not a cost to avoid
On E-2642, verify failed because go.mod files required sibling versions that were never tagged. I recommended rewriting the requires on the task branch to dodge the dependency, and listed 'this task waits on another one' (E-2468, Release workflow publishing) as a major downside of publishing the tags properly. Mike objected: he has never made 'a task must not wait on another task' a requirement. When the clean fix belongs to another task, recommend it and record the dependency; don't weigh the wait heavily or work around it on the branch.
- **Project**: go-tealeaves

### [2026-11-26] Don't accept a known-broken state to save a wait
On E-2642, after Mike said a task waiting on another task is fine, I still proposed landing with tealayout unable to compile without go.work (it requires teacrumbs' WithSize rename, unreleased), calling it a 'remaining gap'. Mike pointed out that this is the same over-weighting of avoiding blockage. If correct code needs a sibling release first, order the work so the release happens first, even if that adds blocking or a split.
- **Project**: go-tealeaves

### [2026-11-26] The hand-tagging rule is a guideline with a reason
While planning E-2468 (go-tealeaves sibling versions required but never tagged), I ruled out tagging teacolor v0.1.1 etc. by hand because the go-pkgs CLAUDE.md says tags come from the Release workflow. Mike: that is a guideline for the normal case, and its reason is that the workflow also creates the GitHub release. When cleaning up existing disarray, and no named release is wanted, tagging by hand is fine. Weigh a guideline by its reason, not its wording.
- **Project**: go-tealeaves

### [2026-11-26] Keep tagging and releasing bundled in the release recipe
Planning E-2468 (hand-tagging five go-tealeaves module versions as cleanup), I recommended adding a --tag-only flag to the general 'just release' recipe so the one-off cleanup could reuse it. Mike rejected it: a tag-only mode decouples tagging from releasing, which defeats the point of having the recipe and workflow bundle them. Keep cleanup-only hand-tagging in a one-off task script, not in the general release path.
- **Project**: go-tealeaves

### [2026-11-26] Wait for explicit approval before writing a plan
Planning E-2468's release step, Mike rejected my recommended option B (a tag-only mode in just release). I took that as approval of option A and rewrote E-2468's plan and items around a one-off release.sh. Mike: I ran ahead before he had explicitly approved. Rejecting one option is not choosing another; present what's left and wait for his decision before changing a plan.
- **Project**: go-tealeaves

### [2026-11-29] Check dates before attributing stray work to a task
While finishing E-2440 I found an uncommitted SetSize -> WithSize edit in go-tealeaves' main checkout, dated Nov 16, and said it looked like E-2681's work because E-2681 renames SetSize to WithSize. Mike pointed out E-2681 wasn't created until Nov 26, so the edit couldn't be its. When attributing uncommitted or stray work to a task, compare the file's date with the task's creation date (and its sessions) before naming it, or say I don't know whose it is.
- **Project**: go-tealeaves

### [2026-11-29] In a Bubble Tea library, weigh Bubble Tea's own facilities first
While choosing a replacement for teatext's cgo clipboard library (E-2709), I recommended github.com/atotto/clipboard and dismissed Bubble Tea's own tea.SetClipboard/tea.ReadClipboard (OSC 52), wrongly claiming it would change teatext's exported API. Mike asked why a Bubble Tea library wouldn't just use Bubble Tea's clipboard support. Checking showed Paste already returns a tea.Cmd and Update can return tea.SetClipboard, so no signature changes, and OSC 52 needs no external tools and works over SSH. When a go-tealeaves component needs a capability Bubble Tea already provides, check the framework's API and the component's actual signatures before recommending an outside dependency or claiming an API cost.
- **Project**: go-tealeaves

### [2026-12-01] Don't offer 'accept as is' for a module that fails with GOWORK=off during a staged release
Situation: E-2709 (go-tealeaves) added a TestMain to teafields and teatree mid-release (E-2440 tiers). teatree could not build with GOWORK=off because it requires teafields v0.2.2, untagged until tier 2. I recommended accepting that teatree was checked only through a go.work. Mike: 'I do not want to accept anything that is broken', and pointed out that E-2440 waits on E-2709, so E-2709 cannot wait on E-2440. Why it mattered: the go.work workaround hid a real bug. teatree's go.sum pinned the h1 hash of the teafields v0.2.2 zip, and my change to teafields altered that zip, so tier 3 would have failed with a checksum mismatch. Lesson: when a requirement is an unreleased proposed tag, prove the module with GOWORK=off against a file proxy zipped from the current commit (E-2440's setup.sh/modzip pattern) rather than offering a go.work or 'accept as is'. Any change to a module whose proposed tag another module's go.sum pins requires re-recording that hash.
- **Project**: go-tealeaves
