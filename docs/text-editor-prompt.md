# Research request: Prior art for a Nano-like text editor component in Bubble Tea (Go)

## Who I am and what I'm building
I maintain "Tea Leaves" (go-tealeaves), a Go component library of reusable
Bubble Tea (TUI) components. I want to add a **generic, embeddable, basic
text editor component** — think Nano, but without Nano's bottom menu and with
a deliberately small subset of features. It must live inside my component
library; I am NOT interested in simply depending on someone else's editor
package. My options are: (a) fork an existing project as a starting point,
(b) build from scratch on top of the Bubble Tea `textarea` primitive, or
(c) extend my own existing textarea-wrapping component (described below).

The deliverable I need from you is a recommendation of **which of those three
paths produces the best component** — judged on technical fit, code quality,
and maintainability, NOT on implementation effort/cost — backed by a survey of
the relevant prior art.

## Hard technical constraints (use these to judge every candidate)
- Language: Go.
- Framework: Bubble Tea (charm.land). I am specifically on **Bubble Tea v2**,
  using the newer **`charm.land/bubbletea/v2`** and **`charm.land/bubbles/v2`**
  import paths (NOT the older `github.com/charmbracelet/bubbletea` v1 paths).
  Most prior art is still on v1 / `github.com/charmbracelet`. For every
  candidate, determine which Bubble Tea major version and import path it
  targets, and how much work a v2 port would be.
- It must be an **embeddable component** (an `tea.Model` I compose into a larger
  app), not a standalone end-user application that owns the whole program loop.
- License must be permissive (MIT/BSD/Apache) so I can fork into an MIT library.

## The editor's MVP feature set (my evaluation rubric)
Must-have (v1 of the component):
1. Multi-line editing of plain UTF-8 text in a scrolling viewport. The viewport
   is a responsive window onto a larger buffer — it must repaint and re-layout
   when the terminal is resized (handle `tea.WindowSizeMsg`); dimensions are NOT
   fixed.
2. Standard cursor movement + editing (arrows, home/end, backspace, delete,
   enter, page up/down).
3. **Cut-line / paste-line like Nano: Ctrl-K cuts the current line into a "cut
   buffer", Ctrl-U pastes it; consecutive Ctrl-K accumulates lines.** This is a
   killer feature for me — note exactly how each candidate handles it (or not).
4. A "kill buffer" / line-clipboard model distinct from character selection.
5. **Buffer-only — NO file I/O in the component.** Loading and saving is
   entirely external (the host app owns the file). The component just needs to
   expose Get/Set text (and ideally per-line access) plus a dirty/modified
   flag. Do not weight file-handling features in candidates; a candidate that
   bakes in file dialogs/paths is a fork liability, not an asset.
6. **Change notification for external autosave**: because the host autosaves
   (on every change / on a timer) the component must surface that the buffer
   changed — a dirty flag, a change event/`tea.Cmd`, or a debounced-change
   signal. Note whether candidates expose any change-notification mechanism.
7. A minimal status/info line (line:col, modified indicator) that the HOST
   renders — the component should expose state, not force chrome.
8. **Line wrapping** — either soft wrap or horizontal scroll for lines wider
   than the viewport. Note which approach each candidate takes; I have not yet
   decided which I want, so I need to understand the trade-offs.
9. **Undo/redo.** Required. Pay close attention to how each candidate models
   undo (data structure, granularity) since the stock `textarea` historically
   lacked it.

Explicit NON-goals / out of scope for this use-case (a candidate carrying lots
of this is a liability, not an asset):
- Incremental search (Ctrl-W in Nano).
- Goto line.
- Syntax highlighting hooks.
- Nano's menu/shortcut bar chrome, file browser, multiple buffers/tabs,
  macros, spell check, syntax config formats, mouse-heavy UX.

## What I already have (this is path (c))
I already have a small component in my library that wraps Bubble Tea's
`textarea`, adding character selection and system-clipboard support
(Ctrl+C/X/V, Shift+Arrow). It does NOT have: Nano-style line cut/paste
(Ctrl-K/Ctrl-U), a kill buffer, undo/redo, a status line, soft-wrap/horizontal-
scroll handling, or change-notification. "Build from scratch on the `textarea`
primitive" (path b) and "extend my existing wrapper" (path c) are therefore
closely related — both build on `textarea`; (c) just starts from my selection/
clipboard layer. I want a clear read on whether the stock v2 `textarea` is a
solid enough foundation that extending it (b/c) beats forking a fuller editor
(a), or whether some existing project has already solved the hard parts (kill
buffer, undo/redo, responsive scrolling viewport) better than I could on top of
`textarea`.

## Research questions to answer
1. **Inventory.** Find every reasonably-maintained open-source project that is
   either (a) a text editor built on Bubble Tea, or (b) a reusable
   editing/textarea component for Bubble Tea richer than the stock `textarea`.
   Search GitHub, pkg.go.dev, awesome-bubbletea lists, Charm's own repos
   (including experimental ones like `charmbracelet/x`), and forum/Discord
   chatter. For each, capture: repo URL, stars, last-commit recency, license,
   Bubble Tea version/import path, and a one-line description.
2. **Foundation analysis.** How capable is the stock `bubbles` `textarea`
   (v2) today? What does it already give me (viewport scrolling, soft wrap,
   line numbers, key handling) and what's missing vs my rubric? Is the v2
   `textarea` meaningfully different from v1?
3. **Feature mapping.** For the top 3-5 candidates, score them against my MVP
   rubric above (especially items 3, 4, 6 — line kill buffer and autosave/
   change events). A table is ideal.
4. **Foundation sufficiency.** Judge whether building on the stock v2
   `textarea` (paths b/c) can reach my full must-have rubric — especially
   responsive scrolling viewport, soft-wrap/horizontal-scroll, undo/redo, and
   the Nano kill buffer — or whether `textarea`'s design forces awkward
   workarounds that a purpose-built editor avoids. This is the crux of the
   fork-vs-extend decision; decide it on technical fit and code quality, not on
   how much effort each path takes.
5. **Design lessons / pitfalls.** Surface hard-won lessons from these projects
   relevant to a small editor: handling wide/Unicode/emoji width, tabs,
   undo/redo data structures (gap buffer vs piece table vs rope vs simple
   slice — what's appropriate at this scale), viewport scrolling correctness,
   and how Nano-style Ctrl-K/Ctrl-U accumulation is typically implemented.
6. **Reference editors for feature design** (not for forking — different
   stack): briefly note how minimal editors like nano, kilo/kibi, and micro
   implement the cut-buffer and autosave-ish behaviors, as design references.

## Deliverable format
- A short executive recommendation up front — one of: **fork project X**,
  **build from scratch on textarea (b)**, or **extend my existing wrapper (c)**
  — with the one-paragraph reason, judged on technical fit and quality (not
  effort).
- A survey table of all candidates with the columns above.
- A feature-mapping table for the top candidates against my rubric.
- A "design lessons" section.
- Cite sources (repo links, docs, issues) for every concrete claim.
Prioritize accuracy over breadth: verify a repo exists and its Bubble Tea
version before recommending it; flag anything you could not confirm.
