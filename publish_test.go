package main

import (
	"errors"
	"os"
	"path/filepath"
	"testing"
)

func TestPublishRollback(t *testing.T) {
	dest := t.TempDir()
	stage := t.TempDir()
	for _, n := range []string{"a", "b", "c"} {
		if err := os.WriteFile(filepath.Join(stage, n), []byte("new"), 0600); err != nil {
			t.Fatal(err)
		}
		if n != "b" {
			if err := os.WriteFile(filepath.Join(dest, n), []byte("old"), 0600); err != nil {
				t.Fatal(err)
			}
		}
	}
	fault := errors.New("injected last rename failure")
	err := publishExport(stage, dest, []string{"a", "b", "c"}, func(from, to string) error {
		if filepath.Base(to) == "c" {
			return fault
		}
		return os.Rename(from, to)
	})
	if !errors.Is(err, fault) {
		t.Fatal(err)
	}
	files, err := os.ReadDir(dest)
	if err != nil || len(files) != 2 {
		t.Fatal(files, err)
	}
	for _, n := range []string{"a", "c"} {
		b, err := os.ReadFile(filepath.Join(dest, n))
		if err != nil || string(b) != "old" {
			t.Fatal(n, err, string(b))
		}
	}
}
