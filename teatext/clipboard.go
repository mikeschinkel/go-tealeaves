package teatext

import (
	"strings"
	"time"

	tea "charm.land/bubbletea/v2"
)

// pasteTimeout bounds how long Paste waits for the terminal to answer an
// OSC 52 clipboard read before it falls back to the in-app copy. Many
// terminals refuse OSC 52 reads and never answer, so this path is common.
const pasteTimeout = 250 * time.Millisecond

// pasteTimeoutMsg ends the wait for the clipboard read that Paste requested.
// Its id names that request, so the timeout of an earlier paste cannot end a
// later one.
type pasteTimeoutMsg struct {
	id int
}

// Copy copies the selected text to the in-app copy. Update, which handles
// the Copy key, also returns tea.SetClipboard so the terminal can set the
// system clipboard through OSC 52.
func (m TextSnipModel) Copy() TextSnipModel {
	if !m.HasSelection() {
		return m
	}

	text := m.SelectedText()
	m = m.writeToClipboard(text)
	return m
}

// Cut copies the selected text to the in-app copy and deletes it. Update,
// which handles the Cut key, also returns tea.SetClipboard so the terminal
// can set the system clipboard through OSC 52.
func (m TextSnipModel) Cut() TextSnipModel {
	if !m.HasSelection() {
		m.log("Cut: no selection, returning early")
		return m
	}

	text := m.SelectedText()
	m.log("Cut: selected text",
		"text", text,
		"text_len", len(text),
	)
	m = m.writeToClipboard(text)
	m.log("Cut: wrote to clipboard, now deleting selection")
	valueBefore := m.Value()
	m = m.deleteSelection()
	valueAfter := m.Value()
	m.log("Cut: deleteSelection completed",
		"value_before_len", len(valueBefore),
		"value_after_len", len(valueAfter),
		"value_changed", valueBefore != valueAfter,
	)
	return m
}

// Paste asks the terminal for the system clipboard through OSC 52 and
// returns the command that reads it. Update inserts the content of the
// tea.ClipboardMsg that answers, replacing any selection. When the answer is
// empty, or does not arrive within pasteTimeout, Update inserts the in-app
// copy instead.
func (m TextSnipModel) Paste() (TextSnipModel, tea.Cmd) {
	m.pasteSeq++
	m.pendingPaste = m.pasteSeq
	id := m.pendingPaste
	return m, tea.Batch(
		tea.ReadClipboard,
		tea.Tick(pasteTimeout, func(time.Time) tea.Msg {
			return pasteTimeoutMsg{id: id}
		}),
	)
}

// isPastePending reports whether a Paste is waiting for the clipboard.
func (m TextSnipModel) isPastePending() bool {
	return m.pendingPaste != 0
}

// handleClipboardMsg inserts the clipboard content that answers a pending
// Paste, or the in-app copy when the content is empty.
func (m TextSnipModel) handleClipboardMsg(msg tea.ClipboardMsg) TextSnipModel {
	text := msg.Content
	m.pendingPaste = 0
	if text == "" {
		text = m.internalClip
	}
	m = m.insertPasted(text)
	return m
}

// handlePasteTimeout inserts the in-app copy when the timeout belongs to the
// pending Paste. A timeout of an earlier, already answered Paste does nothing.
func (m TextSnipModel) handlePasteTimeout(msg pasteTimeoutMsg) TextSnipModel {
	if msg.id != m.pendingPaste {
		goto end
	}
	m.pendingPaste = 0
	m = m.insertPasted(m.internalClip)
end:
	return m
}

// insertPasted inserts text at the cursor, replacing any selection first.
func (m TextSnipModel) insertPasted(text string) TextSnipModel {
	if text == "" {
		goto end
	}
	if m.HasSelection() {
		m = m.deleteSelection()
	}
	// InsertString handles newlines correctly through the textarea
	m.InsertString(text)
end:
	return m
}

// systemClipboardCmd returns the command that sets the system clipboard to
// the in-app copy through OSC 52, or nil when copied is false.
func (m TextSnipModel) systemClipboardCmd(copied bool) tea.Cmd {
	var cmd tea.Cmd
	if !copied {
		goto end
	}
	cmd = tea.SetClipboard(m.internalClip)
end:
	return cmd
}

// SelectedText returns the currently selected text
func (m TextSnipModel) SelectedText() string {
	if !m.HasSelection() {
		return ""
	}

	start, end := m.selection.Normalized()
	lines := m.lines()

	if len(lines) == 0 {
		return ""
	}

	// Single line selection
	if start.Row == end.Row {
		runes := []rune(lines[start.Row])
		endCol := end.Col
		if endCol > len(runes) {
			endCol = len(runes)
		}
		startCol := start.Col
		if startCol > len(runes) {
			startCol = len(runes)
		}
		if startCol > endCol {
			startCol, endCol = endCol, startCol
		}
		return string(runes[startCol:endCol])
	}

	// Multi-line selection
	var result strings.Builder

	// First line (from start.Col to end of line)
	if start.Row < len(lines) {
		runes := []rune(lines[start.Row])
		startCol := start.Col
		if startCol > len(runes) {
			startCol = len(runes)
		}
		result.WriteString(string(runes[startCol:]))
	}

	// Middle lines (complete lines)
	for row := start.Row + 1; row < end.Row && row < len(lines); row++ {
		result.WriteString("\n")
		result.WriteString(lines[row])
	}

	// Last line (from start of line to end.Col)
	if end.Row < len(lines) {
		result.WriteString("\n")
		runes := []rune(lines[end.Row])
		endCol := end.Col
		if endCol > len(runes) {
			endCol = len(runes)
		}
		result.WriteString(string(runes[:endCol]))
	}

	return result.String()
}

// deleteSelection deletes the selected text and clears the selection
func (m TextSnipModel) deleteSelection() TextSnipModel {
	if !m.HasSelection() {
		m.log("deleteSelection: no selection, returning early")
		return m
	}

	start, end := m.selection.Normalized()
	lines := m.lines()

	m.log("deleteSelection: starting",
		"start", start,
		"end", end,
		"num_lines", len(lines),
	)

	if len(lines) == 0 {
		m.selection = m.selection.Clear()
		return m
	}

	// Build new content without the selected text
	var result strings.Builder

	// Text before selection
	for row := 0; row < start.Row && row < len(lines); row++ {
		result.WriteString(lines[row])
		result.WriteString("\n")
	}

	// First line of selection (keep text before start.Col)
	if start.Row < len(lines) {
		runes := []rune(lines[start.Row])
		startCol := start.Col
		if startCol > len(runes) {
			startCol = len(runes)
		}
		result.WriteString(string(runes[:startCol]))
	}

	// Last line of selection (keep text after end.Col)
	if end.Row < len(lines) {
		runes := []rune(lines[end.Row])
		endCol := end.Col
		if endCol > len(runes) {
			endCol = len(runes)
		}
		result.WriteString(string(runes[endCol:]))
	}

	// Text after selection
	for row := end.Row + 1; row < len(lines); row++ {
		result.WriteString("\n")
		result.WriteString(lines[row])
	}

	newValue := result.String()
	m.log("deleteSelection: built new value",
		"new_value_len", len(newValue),
		"new_value_preview", truncateForLog(newValue, 50),
	)

	// Set new value and move cursor to start of selection
	m.SetValue(newValue)
	m.log("deleteSelection: SetValue called, verifying",
		"actual_value_len", len(m.Value()),
		"values_match", m.Value() == newValue,
	)
	m = m.moveCursorTo(start.Row, start.Col)
	m.selection = m.selection.Clear()

	return m
}

// truncateForLog truncates a string for logging purposes
func truncateForLog(s string, maxLen int) string {
	if len(s) <= maxLen {
		return s
	}
	return s[:maxLen] + "..."
}

// writeToClipboard records text as the in-app copy, which Paste falls back
// to when the terminal does not answer a clipboard read.
func (m TextSnipModel) writeToClipboard(text string) TextSnipModel {
	m.internalClip = text
	return m
}
