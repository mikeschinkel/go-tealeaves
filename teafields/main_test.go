package teafields

import (
	"fmt"
	"os"
	"testing"
)

// goldenTERM is the terminal type every test in this package renders under.
// Bubble Tea's renderer picks its escape sequences from TERM (for example,
// erase-character and repeat-character under tmux-256color, plain spaces
// under xterm-256color), so teatest's golden output would otherwise depend
// on the terminal that runs the tests.
const goldenTERM = "xterm-256color"

func TestMain(m *testing.M) {
	err := os.Setenv("TERM", goldenTERM)
	if err != nil {
		fmt.Fprintf(os.Stderr, "setting TERM=%s: %v\n", goldenTERM, err)
		os.Exit(1)
	}
	os.Exit(m.Run())
}
