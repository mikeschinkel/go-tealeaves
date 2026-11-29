## Approach

**teatext's clipboard moves to Bubble Tea's own clipboard commands (OSC 52).** Mike chose this over `github.com/atotto/clipboard` (which needs xclip, xsel or wl-clipboard on Linux at run time, and cannot reach the user's clipboard over SSH) and over installing X11 headers on CI (which leaves users unable to build teatext without cgo). OSC 52 asks the user's terminal to set or read its clipboard, so it needs no tools and no cgo, and works over SSH. In `teatext/clipboard.go`, drop `golang.design/x/clipboard`, `initClipboard` and `clipboardInitialized`.

- **Copy and Cut.** `Copy()` and `Cut()` keep their signatures and keep updating the in-app copy (`internalClip`). `Update`, which handles the Copy and Cut keys, returns `tea.SetClipboard(text)` for the copied text instead of `nil`. Terminals that ignore OSC 52 (macOS's Terminal.app) leave the system clipboard unchanged, and the in-app copy still works.
- **Paste.** `Paste()` keeps its signature `(TextSnipModel, tea.Cmd)`. It records a pending paste (an id, so a late answer to an earlier request is ignored) and returns a batch of `tea.ReadClipboard` and a short `tea.Tick` that times out the request. `Update` handles a `tea.ClipboardMsg` while a paste is pending by inserting its content as `Paste` inserts text today (replacing a selection first). If the reply is empty, or the timeout arrives first, it inserts the in-app copy instead. Many terminals refuse OSC 52 reads, so the timeout path is the common one there. A `tea.ClipboardMsg` with no paste pending is passed on unchanged.
- **The terminal's own paste** (Cmd-V, Ctrl-Shift-V) keeps working as it does now: Bubble Tea delivers it as a `tea.PasteMsg`, which teatext passes to the textarea.
- The package doc says that copying to the system clipboard needs a terminal that supports OSC 52, and that teatext's paste key falls back to the in-app copy when the terminal won't answer a read.
- Bubbles' textarea still imports `github.com/atotto/clipboard` for its own paste key. That stays an indirect dependency; it is pure Go and needs nothing to build.

Tidy teatext and every module that requires it with `GOWORK=off`. No exported name or signature changes; the new message and pending-paste state are unexported.

**Golden tests.** In each module whose tests render through teatest (teamodal, teafields, teatree), a `TestMain` sets `TERM` to one fixed value before any test runs, so the renderer writes the same bytes on every machine. Re-record teamodal's four goldens under it (`go test ./... -update`), and confirm teafields' and teatree's goldens are unchanged.

**Tests for the clipboard.** Copy and Cut return a command whose message sets the clipboard to the selected text. Paste returns a read request; a `tea.ClipboardMsg` then inserts its content; an empty reply or the timeout inserts the in-app copy; a reply after the timeout, or with no paste pending, inserts nothing.

**Release notes.** In `.endless/tasks/e-2440/release.json`, teatext's notes gain a line saying it now copies and pastes through the terminal (OSC 52), so it builds without cgo or X11 headers and works over SSH, with the in-app copy used when the terminal doesn't support it.

**Check.** Every changed module passes `go vet`, `go test -race` and golangci-lint with `GOWORK=off` and `TERM=dumb`, and teatext also with `CGO_ENABLED=0`. On Actions, test.yml's form run for `teatext teamodal` passes.
