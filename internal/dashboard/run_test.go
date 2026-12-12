package dashboard

import (
	"bytes"
	"strings"
	"testing"
	"time"
)

// TestRunQuitsOnQ drives the full bubbletea program headless: input comes
// from an in-memory reader and output goes to a buffer, so no terminal is
// involved.
func TestRunQuitsOnQ(t *testing.T) {
	loader := func() (Snapshot, error) { return testSnapshot(), nil }
	in := strings.NewReader("q")
	var out bytes.Buffer

	done := make(chan error, 1)
	go func() { done <- Run(loader, time.Hour, in, &out) }()

	select {
	case err := <-done:
		if err != nil {
			t.Fatalf("Run: %v", err)
		}
	case <-time.After(30 * time.Second):
		t.Fatalf("Run did not quit on q")
	}

	// Without terminal dimensions, Bubble Tea v2 can exit before painting a frame.
	output := out.String()
	if !strings.Contains(output, "\x1b[?1049h") || !strings.Contains(output, "\x1b[?1049l") {
		t.Fatalf("output missing alternate screen enter or leave sequence:\n%q", output)
	}
}
