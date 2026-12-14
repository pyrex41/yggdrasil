package main

import (
	"os"
	"path/filepath"
	"regexp"
	"strings"
	"testing"
)

// The optional conditional rewriter accepts complete one-line definitions.
// Fresh variable numbers depend on the stage-1 host.
func TestBranchExampleExport(t *testing.T) {
	host := checkHost(t)
	source, err := os.ReadFile("examples/maude/branches.shen")
	if err != nil {
		t.Fatal(err)
	}
	path := filepath.Join(t.TempDir(), "branches.shen")
	if err := os.WriteFile(path, source, 0600); err != nil {
		t.Fatal(err)
	}
	out := t.TempDir()
	if _, err := shake(path, out, host, "sub", true); err != nil {
		t.Fatal(err)
	}
	text, err := os.ReadFile(filepath.Join(out, "branches.kl"))
	if err != nil {
		t.Fatal(err)
	}
	got := regexp.MustCompile(`V[0-9]+`).ReplaceAllString(string(text), "V")
	want := []string{
		"(defun choose (V) (if (if V false true) left right))",
		"(defun classify (V) (if (if (< V 0) false true) nonnegative negative))",
		"(defun reciprocal (V) (if (if (= V 0) false true) (/ 1 V) zero))",
	}
	if strings.Join(strings.FieldsFunc(got, func(r rune) bool { return r == '\n' || r == '\r' }), "\n") != strings.Join(want, "\n") {
		t.Fatalf("check conditional example input format:\n%s", text)
	}
}
