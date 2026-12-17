package main

import (
	"errors"
	"os"
	"path/filepath"
	"strings"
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

// A failed undo cannot end recovery while another original is still in
// the backup directory. Keep the primary and secondary causes observable.
func TestPublishRecoverySteps(t *testing.T) {
	for _, tc := range []struct{ at, also, want string }{
		{"save:b", "", "save:a save:b restore:a close:"},
		{"place:a", "", "save:a save:b place:a restore:b restore:a close:"},
		{"place:c", "restore:b", "save:a save:b place:a place:b place:c remove:b remove:a restore:b restore:a close:"},
		{"place:b", "remove:a", "save:a save:b place:a place:b remove:a restore:b restore:a close:"},
		{"discard:b", "close:", "save:a save:b place:a place:b place:c discard:b discard:a close:"},
		{"close:", "", "save:a save:b place:a place:b place:c discard:b discard:a close:"},
	} {
		t.Run(tc.at, func(t *testing.T) {
			var steps []string
			primary, secondary := errors.New(tc.at), errors.New(tc.also)
			err := replaceExport([]string{"a", "b"}, []string{"a", "b", "c"}, func(op, name string) error {
				key := op + ":" + name
				steps = append(steps, key)
				switch key {
				case tc.at:
					return primary
				case tc.also:
					return secondary
				}
				return nil
			})
			if !errors.Is(err, primary) || tc.also != "" && !errors.Is(err, secondary) || strings.Join(steps, " ") != tc.want {
				t.Fatalf("steps %v, error %v", steps, err)
			}
		})
	}
}

func TestPublishPreservesUnrestoredBackup(t *testing.T) {
	dest, stage := t.TempDir(), t.TempDir()
	for _, name := range []string{"a", "b"} {
		for dir, data := range map[string]string{dest: "old", stage: "new"} {
			if err := os.WriteFile(filepath.Join(dir, name), []byte(data), 0600); err != nil {
				t.Fatal(err)
			}
		}
	}
	fault := errors.New("placement interrupted")
	err := publishExport(stage, dest, []string{"a", "b"}, func(from, to string) error {
		if filepath.Base(to) == "a" {
			return os.Rename(from, to)
		}
		// Prevent restoring b. Recovery must still restore a and preserve b.
		if err := os.Mkdir(to, 0700); err != nil {
			t.Fatal(err)
		}
		return fault
	})
	if !errors.Is(err, fault) {
		t.Fatal(err)
	}
	dirs, err := filepath.Glob(filepath.Join(dest, ".ygg-backup-*"))
	if err != nil || len(dirs) != 1 {
		t.Fatal(dirs, err)
	}
	for _, file := range []string{filepath.Join(dest, "a"), filepath.Join(dirs[0], "b")} {
		if data, err := os.ReadFile(file); err != nil || string(data) != "old" {
			t.Fatal(file, string(data), err)
		}
	}
}
