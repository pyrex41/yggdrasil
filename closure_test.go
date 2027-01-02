package main

import (
	"bytes"
	"crypto/sha256"
	"encoding/json"
	"fmt"
	"os"
	"os/exec"
	"path/filepath"
	"regexp"
	"testing"
)

// Test-only candidate. Neither the lexical graph nor its digest licenses
// publication. Recheck the actual parsed subsequence with the Shen checker.
func TestClosureStudy(t *testing.T) {
	if testing.Short() {
		t.Skip("builds the CLI")
	}
	tmp := t.TempDir()
	exe := filepath.Join(tmp, "yg.exe") // Windows runs nothing without the suffix
	if out, err := exec.Command("go", "build", "-o", exe, ".").CombinedOutput(); err != nil {
		t.Fatalf("%s: %s", err, out)
	}
	read := func(path string) []byte {
		b, err := os.ReadFile(path)
		if err != nil {
			t.Fatal(err)
		}
		return b
	}
	for _, program := range []string{"tests/fib.shen", "experiments/observers/symbolic.shen"} {
		name := filepath.Base(program)
		name = name[:len(name)-len(".shen")]
		dir := filepath.Join(tmp, name)
		if out, err := exec.Command(exe, "shake", "--strict", program, dir).CombinedOutput(); err != nil {
			t.Fatalf("%s: %s", err, out)
		}
		full := read(filepath.Join(dir, "full", "kernel.kl"))
		app := read(filepath.Join(dir, "full", name+".kl"))
		var study struct {
			Dropped []string
			SHA256  string
		}
		if err := json.Unmarshal(read("verification/replay/"+name+"-closure.json"), &study); err != nil {
			t.Fatal(err)
		}
		starts := regexp.MustCompile("(?m)^[(]defun ").FindAllIndex(full, -1)
		var reduced []byte
		i := 0
		for j, at := range starts {
			end := len(full)
			if j+1 < len(starts) {
				end = starts[j+1][0]
			}
			if i < len(study.Dropped) && bytes.HasPrefix(full[at[1]:], []byte(study.Dropped[i]+" ")) {
				i++
				continue
			}
			reduced = append(reduced, full[at[0]:end]...)
		}
		if i != len(study.Dropped) || fmt.Sprintf("%x", sha256.Sum256(reduced)) != study.SHA256 {
			t.Fatal("stale study")
		}
		if err := validateDeletion(full, reduced, app, study.Dropped); err != nil {
			t.Fatal(err)
		}
		if validateDeletion(full, reduced, append(app, []byte("\n(shen.repl)")...), study.Dropped) == nil {
			t.Fatal("accepted new root")
		}
		if os.Getenv("YGG_CLOSURE_AUDIT") == "1" {
			if err := replayDeletion(full, reduced); err != nil {
				t.Fatal(err)
			}
		}
		t.Logf("%s: %d deleted, %d bytes remain", name, i, len(reduced))
	}
}

func TestDeadComponent(t *testing.T) {
	kept := []byte("(defun start () 1)")
	full := append([]byte("(defun a () (b)) (defun b () (a)) "), kept...)
	drop := []string{"a", "b"}
	if err := validateDeletion(full, kept, []byte("(stoutput)"), drop); err != nil {
		t.Fatal(err)
	}
	live := []byte("(defun start () (a))")
	if validateDeletion(bytes.Replace(full, kept, live, 1), live, []byte("(stoutput)"), drop) == nil {
		t.Fatal("accepted live edge")
	}
}
