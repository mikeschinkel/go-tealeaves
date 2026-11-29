// Package teatext wraps Bubble Tea's textarea with text selection and
// clipboard support (Ctrl+C/X/V, Shift+Arrow).
//
// It can operate in multi-line or single-line mode via [TextSnipModelArgs].
//
// # Clipboard
//
// Copy, cut and paste go through the terminal using OSC 52, so teatext needs
// no cgo, no X11 headers and no clipboard tools, and works over SSH. Copying
// to the system clipboard needs a terminal that supports OSC 52; one that
// ignores it leaves the system clipboard unchanged. teatext also keeps an
// in-app copy of what it last copied or cut. Its paste key asks the terminal
// to read the clipboard, and falls back to the in-app copy when the terminal
// won't answer the read (many refuse OSC 52 reads) or the clipboard is empty.
// The terminal's own paste (Cmd-V, Ctrl-Shift-V) arrives as a tea.PasteMsg
// and reaches the textarea as before.
//
// Usage:
//
//	editor := teatext.NewTextSnipModel(nil) // multi-line
//	single := teatext.NewTextSnipModel(&teatext.TextSnipModelArgs{
//	    SingleLine: true,
//	})
//
// # Stability
//
// This package is provisional as of v0.3.0. The public API may change in
// minor releases until promoted to stable.
package teatext
