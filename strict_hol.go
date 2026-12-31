package main

import (
	"context"
	"embed"
	"fmt"
	"os"
	"os/exec"
	"path/filepath"
	"time"
)

//go:embed verification/hol4/*Script.sml
var theories embed.FS

// Only embedded scripts are executable. Pass the exact checked bytes to
// the proof adapter as data, never as generated SML or a Holmakefile.
func replayDeletion(full, reduced []byte) error {
	work, err := os.MkdirTemp("", "ygg-hol-")
	if err != nil {
		return err
	}
	defer os.RemoveAll(work)
	files := map[string][]byte{"full.kl": full, "reduced.kl": reduced}
	for _, name := range []string{"deletionScript.sml", "validationScript.sml", "bundleScript.sml"} {
		files[name], err = theories.ReadFile("verification/hol4/" + name)
		if err != nil {
			return err
		}
	}
	for name, b := range files {
		if err = os.WriteFile(filepath.Join(work, name), b, 0600); err != nil {
			return err
		}
	}
	tool := os.Getenv("HOLMAKE")
	if tool == "" {
		tool = "Holmake"
	}
	ctx, cancel := context.WithTimeout(context.Background(), 2*time.Minute)
	defer cancel()
	cmd := exec.CommandContext(ctx, tool, "-j1", "bundleTheory.uo")
	cmd.Dir = work
	cmd.Stdout = os.Stderr
	cmd.Stderr = os.Stderr
	if err = cmd.Run(); err != nil {
		return fmt.Errorf("HOL4 replay failed: %w", err)
	}
	if st, err := os.Stat(filepath.Join(work, "bundleTheory.dat")); err != nil || st.Size() == 0 {
		return fmt.Errorf("HOL4 did not export bundleTheory")
	}
	fmt.Println("HOL4: ordered deletion and lookup preservation for requests outside the deletion set. Dynamic lookup exclusion remains a premise.")
	return nil
}
