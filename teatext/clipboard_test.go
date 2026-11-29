package teatext

import (
	"reflect"
	"testing"

	tea "charm.land/bubbletea/v2"
)

// --- Layer 1: Clipboard Tests ---

func TestSelectedText_SingleLine(t *testing.T) {
	m := newTestModel()
	// Select "Hello" (first 5 chars on line 0)
	m.selection = m.selection.Begin(Position{Row: 0, Col: 0})
	m.selection = m.selection.Extend(Position{Row: 0, Col: 5})

	text := m.SelectedText()
	if text != "Hello" {
		t.Errorf("expected 'Hello', got %q", text)
	}
}

func TestSelectedText_MultiLine(t *testing.T) {
	m := newTestModel()
	// Select from "World" to "Second"
	m.selection = m.selection.Begin(Position{Row: 0, Col: 6})
	m.selection = m.selection.Extend(Position{Row: 1, Col: 6})

	text := m.SelectedText()
	expected := "World\nSecond"
	if text != expected {
		t.Errorf("expected %q, got %q", expected, text)
	}
}

func TestSelectedText_NoSelection(t *testing.T) {
	m := newTestModel()
	text := m.SelectedText()
	if text != "" {
		t.Errorf("expected empty string with no selection, got %q", text)
	}
}

func TestCopy(t *testing.T) {
	m := newTestModel()
	// Select "Hello"
	m.selection = m.selection.Begin(Position{Row: 0, Col: 0})
	m.selection = m.selection.Extend(Position{Row: 0, Col: 5})

	m = m.Copy()

	// Check internal clipboard (mock)
	if m.internalClip != "Hello" {
		t.Errorf("expected internalClip='Hello', got %q", m.internalClip)
	}
	// Selection should still be active after copy
	if !m.HasSelection() {
		t.Error("expected selection to remain active after Copy")
	}
}

func TestCut(t *testing.T) {
	m := newTestModel()
	// Select "Hello"
	m.selection = m.selection.Begin(Position{Row: 0, Col: 0})
	m.selection = m.selection.Extend(Position{Row: 0, Col: 5})

	m = m.Cut()

	// Check internal clipboard
	if m.internalClip != "Hello" {
		t.Errorf("expected internalClip='Hello', got %q", m.internalClip)
	}
	// Selection should be cleared after cut
	if m.HasSelection() {
		t.Error("expected selection cleared after Cut")
	}
	// "Hello" should be removed from content
	value := m.Value()
	if len(value) > 0 && value[0] == 'H' {
		t.Error("expected 'Hello' to be removed from content")
	}
}

func TestPaste_WithSelection(t *testing.T) {
	m := newTestModel()
	// Select "Hello"
	m.selection = m.selection.Begin(Position{Row: 0, Col: 0})
	m.selection = m.selection.Extend(Position{Row: 0, Col: 5})

	m, _ = m.Paste()
	m, _ = m.Update(tea.ClipboardMsg{Content: "Goodbye", Selection: 'c'})

	value := m.Value()
	if len(value) < 7 || value[:7] != "Goodbye" {
		t.Errorf("expected value to start with 'Goodbye', got %q", value[:min(20, len(value))])
	}
	// Selection should be cleared
	if m.HasSelection() {
		t.Error("expected selection cleared after paste with selection")
	}
}

// selectHello selects "Hello", the first 5 chars of line 0.
func selectHello(m TextSnipModel) TextSnipModel {
	m.selection = m.selection.Begin(Position{Row: 0, Col: 0})
	m.selection = m.selection.Extend(Position{Row: 0, Col: 5})
	return m
}

// valueStart returns the first n bytes of the model's value.
func valueStart(m TextSnipModel, n int) string {
	value := m.Value()
	return value[:min(n, len(value))]
}

func TestUpdate_CopyKeySetsSystemClipboard(t *testing.T) {
	m := selectHello(newTestModel())

	m, cmd := m.Update(tea.KeyPressMsg{Code: 'c', Mod: tea.ModCtrl})

	if cmd == nil {
		t.Fatal("expected a command from the Copy key, got nil")
	}
	want := tea.SetClipboard("Hello")()
	if got := cmd(); got != want {
		t.Errorf("expected msg %#v, got %#v", want, got)
	}
	if m.internalClip != "Hello" {
		t.Errorf("expected internalClip='Hello', got %q", m.internalClip)
	}
}

func TestUpdate_CutKeySetsSystemClipboard(t *testing.T) {
	m := selectHello(newTestModel())

	m, cmd := m.Update(tea.KeyPressMsg{Code: 'x', Mod: tea.ModCtrl})

	if cmd == nil {
		t.Fatal("expected a command from the Cut key, got nil")
	}
	want := tea.SetClipboard("Hello")()
	if got := cmd(); got != want {
		t.Errorf("expected msg %#v, got %#v", want, got)
	}
	if m.internalClip != "Hello" {
		t.Errorf("expected internalClip='Hello', got %q", m.internalClip)
	}
	if got := valueStart(m, 6); got != " World" {
		t.Errorf("expected value to start with ' World', got %q", got)
	}
}

func TestUpdate_CopyKeyNoSelectionReturnsNoCmd(t *testing.T) {
	m := newTestModel()

	_, cmd := m.Update(tea.KeyPressMsg{Code: 'c', Mod: tea.ModCtrl})

	if cmd != nil {
		t.Errorf("expected nil command with no selection, got %#v", cmd())
	}
}

func TestPaste_RequestsClipboardRead(t *testing.T) {
	m := newTestModel()

	m, cmd := m.Paste()

	if cmd == nil {
		t.Fatal("expected a command from Paste, got nil")
	}
	batch, ok := cmd().(tea.BatchMsg)
	if !ok {
		t.Fatalf("expected tea.BatchMsg, got %T", cmd())
	}
	if len(batch) != 2 {
		t.Fatalf("expected 2 commands in batch, got %d", len(batch))
	}
	// batch[1] is the timeout tick; running it would sleep pasteTimeout
	if got, want := batch[0](), tea.ReadClipboard(); !reflect.DeepEqual(got, want) {
		t.Errorf("expected first command to read the clipboard (%T), got %T", want, got)
	}
	if !m.isPastePending() {
		t.Error("expected a paste to be pending after Paste")
	}
	if got := m.Value(); got != "Hello World\nSecond line\nThird line" {
		t.Errorf("expected Paste alone to leave value unchanged, got %q", got)
	}
}

func TestPaste_ClipboardReplyInserted(t *testing.T) {
	m := newTestModel()
	m = m.writeToClipboard("INAPP")

	m, _ = m.Paste()
	m, cmd := m.Update(tea.ClipboardMsg{Content: "PASTED", Selection: 'c'})

	if cmd != nil {
		t.Errorf("expected nil command, got %#v", cmd())
	}
	if got := valueStart(m, 11); got != "PASTEDHello" {
		t.Errorf("expected value to start with 'PASTEDHello', got %q", got)
	}
	if m.isPastePending() {
		t.Error("expected no paste pending after the reply")
	}
}

func TestPaste_EmptyReplyInsertsInAppCopy(t *testing.T) {
	m := newTestModel()
	m = m.writeToClipboard("INAPP")

	m, _ = m.Paste()
	m, _ = m.Update(tea.ClipboardMsg{Selection: 'c'})

	if got := valueStart(m, 10); got != "INAPPHello" {
		t.Errorf("expected value to start with 'INAPPHello', got %q", got)
	}
}

func TestPaste_TimeoutInsertsInAppCopy(t *testing.T) {
	m := newTestModel()
	m = m.writeToClipboard("INAPP")

	m, _ = m.Paste()
	m, _ = m.Update(pasteTimeoutMsg{id: m.pendingPaste})

	if got := valueStart(m, 10); got != "INAPPHello" {
		t.Errorf("expected value to start with 'INAPPHello', got %q", got)
	}
	if m.isPastePending() {
		t.Error("expected no paste pending after the timeout")
	}
}

func TestPaste_LateReplyAfterTimeoutInsertsNothing(t *testing.T) {
	m := newTestModel()
	m = m.writeToClipboard("INAPP")

	m, _ = m.Paste()
	m, _ = m.Update(pasteTimeoutMsg{id: m.pendingPaste})
	m, _ = m.Update(tea.ClipboardMsg{Content: "LATE", Selection: 'c'})

	if got := valueStart(m, 10); got != "INAPPHello" {
		t.Errorf("expected value to start with 'INAPPHello', got %q", got)
	}
}

func TestPaste_StaleTimeoutIgnored(t *testing.T) {
	m := newTestModel()
	m = m.writeToClipboard("INAPP")

	m, _ = m.Paste()
	staleID := m.pendingPaste
	m, _ = m.Update(tea.ClipboardMsg{Content: "FIRST", Selection: 'c'})
	m, _ = m.Paste()
	m, _ = m.Update(pasteTimeoutMsg{id: staleID})

	if !m.isPastePending() {
		t.Error("expected the second paste to stay pending after a stale timeout")
	}
	if got := valueStart(m, 10); got != "FIRSTHello" {
		t.Errorf("expected value to start with 'FIRSTHello', got %q", got)
	}
}

func TestUpdate_ClipboardMsgNoPastePendingUnchanged(t *testing.T) {
	m := newTestModel()
	m = m.writeToClipboard("INAPP")

	m, _ = m.Update(tea.ClipboardMsg{Content: "UNASKED", Selection: 'c'})

	if got := m.Value(); got != "Hello World\nSecond line\nThird line" {
		t.Errorf("expected value unchanged, got %q", got)
	}
}

func TestUpdate_TerminalPasteReachesTextarea(t *testing.T) {
	m := newTestModel()

	m, _ = m.Update(tea.PasteMsg{Content: "TERM"})

	if got := valueStart(m, 9); got != "TERMHello" {
		t.Errorf("expected value to start with 'TERMHello', got %q", got)
	}
}
