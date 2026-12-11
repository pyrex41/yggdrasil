package main

import (
	"os"
	"path/filepath"
	"regexp"
	"strconv"
	"strings"
	"testing"
)

func initSets(t *testing.T, dir string) []string {
	t.Helper()
	b, err := os.ReadFile(filepath.Join(dir, "kernel.kl"))
	if err != nil {
		t.Fatal(err)
	}
	re := regexp.MustCompile(`\(set\s+([^\s()]+)`)
	var out []string
	inInit := false
	for _, line := range strings.Split(string(b), "\n") {
		if strings.HasPrefix(strings.TrimSpace(line), "(defun shen.initialise") {
			inInit = true
		}
		if inInit {
			for _, m := range re.FindAllStringSubmatch(line, -1) {
				out = append(out, m[1])
			}
		}
	}
	return out
}

func manifestValue(t *testing.T, dir, key string) string {
	t.Helper()
	b, err := os.ReadFile(filepath.Join(dir, "yggdrasil.manifest.txt"))
	if err != nil {
		t.Fatalf("reading manifest: %v", err)
	}
	for _, line := range strings.Split(string(b), "\n") {
		if v, ok := strings.CutPrefix(line, key+"="); ok {
			return v
		}
	}
	t.Fatalf("manifest has no %s= line:\n%s", key, b)
	return ""
}

func isSubsequence(small, big []string) bool {
	i := 0
	for _, b := range big {
		if i < len(small) && small[i] == b {
			i++
		}
	}
	return i == len(small)
}

func TestPruneInitIsSubset(t *testing.T) {
	if defaultHost() == nil {
		t.Skip("no stage-1 Shen host available")
	}
	prog := filepath.Join("tests", "hello.shen")
	unpruned := t.TempDir()
	pruned := t.TempDir()

	if _, err := shakeMode(prog, unpruned, nil, "sub", false, shakeOpts{}); err != nil {
		t.Fatalf("unpruned shake: %v", err)
	}
	if _, err := shakeMode(prog, pruned, nil, "sub", false, shakeOpts{
		pruneInit: true,
		portReads: []string{"*stoutput*", "*stinput*"},
	}); err != nil {
		t.Fatalf("pruned shake: %v", err)
	}

	if got := manifestValue(t, unpruned, "pruned-init"); got != "0" {
		t.Errorf("unpruned manifest pruned-init=%q, want 0", got)
	}
	n, err := strconv.Atoi(manifestValue(t, pruned, "pruned-init"))
	if err != nil || n <= 0 {
		t.Errorf("pruned manifest pruned-init=%q, want > 0", manifestValue(t, pruned, "pruned-init"))
	}
	before := initSets(t, unpruned)
	after := initSets(t, pruned)
	if !isSubsequence(after, before) {
		t.Errorf("pruned init sets are not an ordered subsequence of unpruned init sets")
	}
	if len(after) >= len(before) {
		t.Errorf("expected fewer init sets after pruning: before=%d after=%d", len(before), len(after))
	}
}
