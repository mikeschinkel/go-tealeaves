# Tea Leaves: Scratch-pad editor component — design reference

**Status:** design handoff for implementation in a separate session.
**Scope:** a single, embeddable, basic text-editor component for the `go-tealeaves`
library, built on the Bubble Tea **v2** `textarea` primitive. This document is
self-contained; an implementer should not need the prior research conversation.

---

## 1. Context and decision (already settled — do not relitigate)

The component is a small, embeddable `tea.Model` for a **scratch-pad note taker**.
The host application (not this component) auto-saves the note's text to a field in a
SQLite database. The component's only obligation toward auto-save is to *make it
possible*: expose the current text and signal when it has changed. The component
owns **no** file or DB I/O.

The chosen build path is **extend the stock v2 `textarea`**, not fork an existing
editor. Rationale, briefly: the stock v2 `textarea` already solves the hard parts
(responsive scrolling viewport, soft-wrap *and* horizontal-scroll, Unicode/
double-width correctness via `uniseg`/`runewidth`, `tea.WindowSizeMsg` relayout,
paging, real-cursor support). The only credible fork target (`kujtimiihoxha/vimtea`)
is a *modal* Vim editor on the *v1* import path — wrong architecture and wrong
version. The features `textarea` lacks (kill buffer, undo/redo, change
notification, an exposed status model) are small, orthogonal layers that are
cleaner to add on top than to retrofit out of someone else's editor.

### Hard constraints

- Language: Go.
- Framework: Bubble Tea **v2**. Import paths are `charm.land/bubbletea/v2`,
  `charm.land/bubbles/v2`, `charm.land/lipgloss/v2`. **Not** the older
  `github.com/charmbracelet/...` v1 paths.
- The component is an embeddable `tea.Model` composed into a larger app. It does
  **not** own the program loop, the alt-screen, or the window.
- License target: MIT.

### The single most important constraint to design around

The stock `textarea` keeps its text buffer (`[][]rune`) in **unexported** fields.
You cannot reach into it. Every operation — kill buffer, undo, change detection —
must be expressed through `textarea`'s public API: read state, compute new full
text, push it back via `SetValue`, then restore the cursor. This is workable for
every feature here, but it dictates the architecture in section 4.

A related gotcha: `textarea`/viewport content must be set during **`Update`**, not
during `View`. Setting it in `View` mutates a copy of the model and does not
persist. Keep all mutation in `Update`.

---

## 2. MVP feature set

Must-have for v1 of the component:

1. Multi-line editing of plain UTF-8 text in a scrolling viewport that re-lays-out
   on terminal resize (`tea.WindowSizeMsg`). Dimensions are not fixed.
2. Standard cursor movement + editing: arrows, home/end, backspace, delete, enter,
   page up/down.
3. **Nano-style cumulative line cut/paste:** Ctrl-K cuts the current line to the
   unified clipboard; Ctrl-U pastes it (Ctrl-V also pastes it). *Consecutive* Ctrl-K
   presses accumulate lines; any non-Ctrl-K key resets accumulation so the next
   Ctrl-K starts a fresh cut. (See section 5.)
4. A line-oriented cut (Ctrl-K) that writes to the **same unified clipboard** as the
   wrapper's existing character-selection / system-clipboard layer (Ctrl+C/X/V) —
   not a separate buffer.
5. **Buffer-only — no file/DB I/O.** Expose Get/Set text (and per-line read access)
   plus a dirty flag. Saving is entirely the host's job.
6. **Change notification for external auto-save:** a dirty flag the host can read,
   plus a change `tea.Cmd` the host can debounce. The component never runs a timer
   or a save itself.
7. A minimal status model (line:col, modified indicator) that the **host** renders.
   The component exposes state; it does not draw chrome.
8. **Undo/redo** from day one (see section 4 — this drives the whole architecture).
9. Line wrapping: soft-wrap by default, with horizontal-scroll as a configurable
   alternative (both inherited from the v2 viewport).

Explicit non-goals (carrying these would be a liability): incremental search, goto
line, syntax highlighting, menu/shortcut chrome, file browser, multiple buffers/
tabs, macros, spell check, mouse-heavy UX.

---

## 3. What the stock v2 `textarea` already provides (do not rebuild)

- **Scrolling viewport** with soft-wrap (`SoftWrap` field; when false, horizontal
  scroll instead) and a configurable left gutter (`LeftGutterFunc`, usable for line
  numbers).
- **Resize** via `SetWidth(int)` / `SetHeight(int)`.
- **Cursor + editing + paging:** arrows, home/end, word motion, backspace/delete,
  enter, PageUp/PageDown, MoveToBegin/MoveToEnd, ScrollYOffset/ScrollPosition.
- **Unicode / double-width / grapheme** correctness via `mattn/go-runewidth` and
  `rivo/uniseg`. (Do not hand-roll width math.)
- **Real cursor** (opt-in: set `VirtualCursor = false`, use `Model.Cursor()`).
  Virtual cursor is the default.
- **Status data sources:** `Value() string`, `Line() int`, `LineCount() int`,
  `LineInfo()`, and cursor-column methods — enough to let the host render line:col.

What it does **not** provide, and you must add: undo/redo, any line kill buffer
(Ctrl-K/Ctrl-U), a dirty flag / change `tea.Cmd`, and an assembled status model.

---

## 4. Architecture: the single-mutation chokepoint

This is the core of the design. **Every edit that changes buffer text flows through
one internal method.** Undo, dirty-tracking, and change-notification all hang off
that one chokepoint. This is what keeps undo cheap and keeps the three cross-cutting
concerns from scattering across the `Update` switch.

### 4.1 Model shape (illustrative)

```go
type Model struct {
    ta textarea.Model // the stock v2 textarea primitive

    // Undo/redo: snapshots of full text + cursor at logical edit boundaries.
    undo []snapshot
    redo []snapshot

    // Line cut accumulation. Ctrl-K writes into the UNIFIED clipboard (the same
    // one the wrapper's Ctrl+C/X/V use) — there is no separate cut buffer. This
    // flag only governs whether consecutive Ctrl-K presses accumulate or replace.
    lastWasKillK bool // true iff the immediately preceding command was Ctrl-K

    dirty bool
}

type snapshot struct {
    text   string
    row    int
    col    int
}
```

`textarea.Model` is embedded as a field (composition), not embedded anonymously —
you want to control which methods are public on your component, and you must
intercept mutations rather than let callers drive the textarea directly.

### 4.2 The chokepoint

Conceptually:

```
applyEdit(mutate func()):
    pushUndoSnapshot()      // capture pre-edit text + cursor (subject to coalescing, 4.4)
    mutate()                // run the actual textarea mutation
    dirty = true
    return changeCmd()      // tea.Cmd the host can observe/debounce
```

Rules:

- **Nothing** mutates `ta`'s text except through `applyEdit`. Typing, Ctrl-K,
  Ctrl-U paste, and `SetValue` all go through it.
- Pure cursor movement and scrolling do **not** go through `applyEdit` (they don't
  change text, so no snapshot, no dirty, no change event) — but a non-Ctrl-K key,
  including a movement key, **does** reset `lastWasKillK` (section 5).
- Because the buffer is unexported, "capture text" = `ta.Value()`, and "restore" =
  `ta.SetValue(text)` followed by restoring cursor row/col via the cursor methods.

### 4.3 Undo/redo

Use **full-text snapshots**, not a rope/piece-table/gap-buffer. At scratch-pad
scale a snapshot is a short string; the simplicity is worth far more than the
memory. (This is the same basic approach vimtea uses, and it's the right call
here.) Snapshot the *string* value plus cursor position — this sidesteps the
unexported-buffer constraint entirely.

- `pushUndoSnapshot()` appends the **pre-edit** state to `undo` and clears `redo`.
- `Undo()`: if `undo` non-empty, push current state to `redo`, pop `undo`,
  `SetValue` the popped text, restore cursor.
- `Redo()`: symmetric.
- Cap the undo stack (100 is a fine default) to bound memory.
- Expose `CanUndo() bool` / `CanRedo() bool` for host status rendering.

### 4.4 Undo granularity (coalescing)

Per-keystroke undo feels wrong (one undo per letter). Snapshot at **logical
boundaries**:

- A run of ordinary character insertions coalesces into **one** undo step. Practical
  rule: only push a fresh snapshot when the edit *kind* changes (typing → deletion,
  text-edit → Ctrl-K, etc.) or when a word boundary / newline is typed. A simple,
  good-enough first cut: coalesce consecutive insertions, and break the run on
  Enter, on any deletion, on any kill/paste, and on cursor movement.
- Each **Ctrl-K is its own discrete undo step**, even within an accumulating run.
  (So undo after three cumulative Ctrl-Ks steps back one cut at a time. This matches
  user expectation better than collapsing the whole run.)
- Each Ctrl-U paste is one undo step.

Coalescing is a refinement, not a correctness requirement — if the first
implementation snapshots a bit too eagerly, undo still *works*, it just feels
granular. Get the chokepoint right first; tune coalescing second.

---

## 5. Nano-style cut/paste (rubric items 3–4)

### 5.1 Exact behavior to implement

- **Ctrl-K (cut line):** remove the current line from the buffer and place it on the
  **unified clipboard** — the same clipboard the wrapper's Ctrl+C/X/V already use.
    - If the **previous command was also Ctrl-K** (`lastWasKillK == true`): *append*
      the cut line to whatever is already on the clipboard (accumulate).
    - Otherwise: *replace* the clipboard contents with just this line.
    - Set `lastWasKillK = true` after handling.
- **Any other key/command** (typing, movement, paste, delete, etc.): set
  `lastWasKillK = false`. This is the reset that makes the next Ctrl-K start fresh.
- **Ctrl-U (paste):** insert the full clipboard contents at the cursor. Repeated
  Ctrl-U pastes the same content again (it does **not** clear the clipboard).
  Ctrl-V (the wrapper's existing paste) pastes the same clipboard — Ctrl-U is just a
  Nano-familiar alias.

This keeps the Nano *accumulation* feel — consecutive ^K accumulates; a ^K after any
other keystroke starts a fresh cut — while using a single shared clipboard rather
than Nano's separate internal cutbuffer. The accumulation rule is independent of
which buffer is used; only the storage target changed.

### 5.2 One unified clipboard

Ctrl-K writes into the **same** clipboard as the wrapper's existing Ctrl+C/X/V
selection support; there is no separate cut buffer. Ctrl-U and Ctrl-V both paste
from it. This is simpler, is less surprising for a low-friction scratch-pad, and
matches the common expectation that "Ctrl-K fills the clipboard."

The one behavior consequence to be aware of (not a bug): because line-kill and
system copy share storage, they can overwrite each other. A `Ctrl-K` after a system
copy replaces the copied content (unless the previous command was also `Ctrl-K`, per
the accumulation rule), and a system copy after a `Ctrl-K` run replaces the killed
lines. For a single-note scratch-pad this is fine and expected.

Note this is a deliberate departure from Nano's internals: Nano keeps its line
cutbuffer separate from marked-selection cut. We chose unified storage on purpose.
If a future use-case needs line-kill insulated from the system clipboard, that
becomes a separate buffer behind the same keys — the public API (section 10) does
not change, so this is not a corner we're painting into.

### 5.3 Implementation note

Both Ctrl-K and Ctrl-U change text, so both go through `applyEdit` (section 4.2) and
therefore both produce undo snapshots, set `dirty`, and emit the change `tea.Cmd`.
Ctrl-K additionally writes the unified clipboard and sets `lastWasKillK`; the
`lastWasKillK = false` reset for all other keys should live at the top of the key
handling in `Update`, before the per-key switch, so it can't be forgotten.

Use whatever clipboard accessor the existing wrapper already exposes (the same one
backing Ctrl+C/X/V) as the read/write target for Ctrl-K's accumulate-or-replace and
for Ctrl-U's paste — do not introduce a second storage field.

Since you can't edit the rune buffer directly, "remove the current line" is
expressed as: read `Value()`, split on `\n`, drop the cursor's line, re-join,
`SetValue`, restore cursor to a sensible position (start of the line that now
occupies the old row, clamped). Same pattern for paste: splice the clipboard text
into the value string at the cursor offset.

---

## 6. Change notification for auto-save (rubric items 5–6)

The host auto-saves to SQLite. The component's contract:

- `Value() string` — current full text. This is what the host writes to the DB
  field. (String in, string out — never expose the internal line structure at the
  API boundary; the SQLite field is a string and you want to stay free to change
  internals.)
- `SetValue(string)` — load text (e.g. when the host hydrates the note from the DB).
  Goes through the chokepoint; decide whether a programmatic load should reset undo
  and clear dirty (it usually should — a freshly loaded note is "clean").
- `Dirty() bool` — true since the last `MarkSaved()`.
- `MarkSaved()` — host calls this after a successful DB write to clear the flag.
- **Change `tea.Cmd`:** every text-changing edit returns a `tea.Cmd` carrying a
  small `ChangedMsg{}`. The host listens for it and debounces its own save (timer /
  every-N-changes — the host's policy, not the component's).

The component **never** owns a timer, never writes to the DB, never decides *when*
to save. It only makes saving *possible* by surfacing "text changed" and "here's the
text."

---

## 7. Status model (rubric item 7)

Expose state; render nothing. Provide getters the host composes into its own status
line:

- `CursorLine() int`, `CursorColumn() int` (1-based for display) — from `textarea`'s
  `Line()` + cursor-column methods.
- `LineCount() int`.
- `Dirty() bool` (doubles as the "modified" indicator — mirrors Nano's "Modified").
- `CanUndo() bool` / `CanRedo() bool` if the host wants to show them.

The component's own `View()` renders only the editing surface (the `textarea`), no
status bar, no help line.

---

## 8. Wrapping (rubric item 9)

Default to **soft-wrap** (`SoftWrap = true` on the underlying viewport). Expose a
single toggle/option so the host can switch to horizontal-scroll instead. Both modes
are inherited from the v2 viewport; this is a configuration choice, not an
implementation task. Don't agonize — it's cheap to change later.

Tabs are a rendering decision: pick a fixed tab width, be consistent between edit
and display. (Inherited width-correctness handles the rest.)

---

## 9. Update-loop wiring (sketch)

```go
func (m Model) Update(msg tea.Msg) (Model, tea.Cmd) {
    switch msg := msg.(type) {

    case tea.WindowSizeMsg:
        // host forwards this; relayout.
        m.ta.SetWidth(msg.Width)
        m.ta.SetHeight(msg.Height) // or a host-chosen sub-rectangle
        return m, nil

    case tea.KeyPressMsg: // NOTE: v2 uses KeyPressMsg, not KeyMsg
        isKillK := msg.String() == "ctrl+k"
        if !isKillK {
            m.lastWasKillK = false // the Nano reset, before the switch
        }

        switch msg.String() {
        case "ctrl+k":
            return m.applyKillLine()      // accumulate-or-replace; through chokepoint
        case "ctrl+u":
            return m.applyPasteClipboard()  // through chokepoint
        case "ctrl+z":
            return m.Undo()
        case "ctrl+y": // or your chosen redo binding
            return m.Redo()
        }
        // fall through: ordinary editing keys go to the textarea via the chokepoint
        return m.applyTextareaUpdate(msg)
    }

    // non-key messages the textarea cares about (cursor blink, paste msg, etc.)
    return m.passthroughToTextarea(msg)
}
```

Notes:
- v2 delivers key events as `tea.KeyPressMsg` (v1 was `tea.KeyMsg`). The textarea's
  own keymap uses the v2 binding types.
- `applyTextareaUpdate` is the chokepoint wrapper around `m.ta.Update(msg)` for
  text-changing keys: snapshot (with coalescing), run `ta.Update`, set dirty, return
  change cmd.
- Pure-movement keys technically pass through `ta.Update` too; if you route them
  through the chokepoint, have the chokepoint detect "value unchanged" (compare
  `Value()` before/after) and skip snapshot/dirty/change in that case. Comparing the
  string is cheap at this scale and is the simplest correct way to tell "did this
  key actually change text" given the unexported buffer.

---

## 10. Public API surface (the part that's expensive to change — get it right)

Stable, string-oriented, host-driven:

```
New(opts ...Option) Model

// tea.Model
Init() tea.Cmd
Update(tea.Msg) (Model, tea.Cmd)
View() string

// Text I/O (string at the boundary; never expose internal line structure)
Value() string
SetValue(string)
Line(i int) (string, bool)   // optional per-line READ access; read-only

// Change / save integration
Dirty() bool
MarkSaved()
// + a ChangedMsg{} emitted via tea.Cmd on every text change

// Undo
Undo() (Model, tea.Cmd)
Redo() (Model, tea.Cmd)
CanUndo() bool
CanRedo() bool

// Status (read-only)
CursorLine() int
CursorColumn() int
LineCount() int

// Focus (textarea passthrough)
Focus() tea.Cmd
Blur()
Focused() bool
```

Corner-avoidance guarantees this API gives you: the cut/paste model, the status-line
content, and soft-wrap-vs-scroll are all *internal* or *option-level* and can change
without breaking callers. The kill buffer could later become unified-with-clipboard,
or distinct-with-a-real-kill-ring, without touching this surface. The string-based
text I/O keeps the SQLite integration trivial regardless of internal representation.

---

## 11. Implementation order (suggested)

1. Compose `textarea` into `Model`; wire `Update`/`View`/`Focus`; confirm basic
   editing + resize work. (Mostly passthrough.)
2. Build the **chokepoint** (`applyEdit`) with dirty-flag + `ChangedMsg` — even
   before undo. This is the architectural spine.
3. Add **undo/redo** on top of the chokepoint (snapshots, stacks, caps). Add
   coalescing once it works.
4. Add the **cumulative line cut/paste** (Ctrl-K accumulate/replace into the unified
   clipboard + `lastWasKillK` reset, Ctrl-U paste), routed through the chokepoint.
5. Add the **status getters**.
6. Add the **wrap option** (soft-wrap default; horizontal-scroll toggle).
7. Confirm Unicode/wide-char editing and resize still behave (they're inherited, but
   verify against the chokepoint's SetValue round-trips).

---

## 12. Known pitfalls checklist

- [ ] All text mutation goes through the chokepoint — nothing mutates `ta` text
  directly.
- [ ] Content is set in `Update`, never in `View`.
- [ ] `lastWasKillK` is reset for every non-Ctrl-K key, at the top of key handling.
- [ ] Cursor position is restored after every `SetValue` round-trip.
- [ ] Undo snapshots are pre-edit state; `redo` is cleared on a new edit.
- [ ] Ctrl-K writes the unified clipboard (no second storage field); Ctrl-U and
  Ctrl-V both paste from it.
- [ ] `Value()`/`SetValue()` are the only text-I/O at the API boundary (no line
  structure leaks out).
- [ ] The component owns no timer and no DB/file I/O.
- [ ] v2 message type is `tea.KeyPressMsg`, not `tea.KeyMsg`.
- [ ] Import paths are `charm.land/...`, not `github.com/charmbracelet/...`.