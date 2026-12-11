package main

import (
	"os"
	"path/filepath"
	"strings"
	"testing"
)

// Read-data mode (#27; yggdrasil.shen, "read-data mode"). A program that
// declares (set yggdrasil.*read-data* true) and mentions no eval entry point
// outside the reader family shakes eval-free, with the reader kept and the
// reader's own paths to eval replaced by named errors. These tests hold the
// two halves #27 asked for -- the declared reader shakes needs-eval=false,
// and a read value that does reach eval still demands needs-eval=true --
// plus the equivalence obligation the replacement carries.

func shakeManifest(t *testing.T, prog string, host []string) string {
	t.Helper()
	out := t.TempDir()
	if _, err := shake(prog, out, host, "sub", true); err != nil {
		t.Fatalf("shake %s: %v", prog, err)
	}
	b, err := os.ReadFile(filepath.Join(out, "yggdrasil.manifest.txt"))
	if err != nil {
		t.Fatal(err)
	}
	return string(b)
}

func TestReadDataModeIsDecidedByDeclarationAndEntryPoints(t *testing.T) {
	host := checkHost(t)

	m := shakeManifest(t, "tests/read-data.shen", host)
	if v := manifestKey(t, m, "needs-eval"); v != "false" {
		t.Errorf("read-data: needs-eval=%s, want false", v)
	}
	if v := manifestKey(t, m, "read-data"); v != "true" {
		t.Errorf("read-data: read-data=%s, want true", v)
	}
	if !strings.Contains(m, "\ncannot-reach=eval\n") {
		t.Errorf("read-data: the manifest does not certify cannot-reach=eval:\n%s", m)
	}

	// The falsifying half: the same declaration, but the read value is
	// evaluated. The declaration must be inert.
	m = shakeManifest(t, "tests/read-data-eval.shen", host)
	if v := manifestKey(t, m, "needs-eval"); v != "true" {
		t.Errorf("read-data-eval: needs-eval=%s, want true: the read value reaches eval", v)
	}
	if strings.Contains(m, "read-data=") {
		t.Errorf("read-data-eval: an eval-capable shake wrote a read-data= key:\n%s", m)
	}

	// And without the declaration, `read` is an eval entry point as it
	// always was.
	src, err := os.ReadFile("tests/read-data.shen")
	if err != nil {
		t.Fatal(err)
	}
	undeclared := strings.Replace(string(src), "(set yggdrasil.*read-data* true)", "", 1)
	if undeclared == string(src) {
		t.Fatal("tests/read-data.shen no longer carries the declaration this test removes")
	}
	prog := filepath.Join(t.TempDir(), "undeclared.shen")
	if err := os.WriteFile(prog, []byte(undeclared), 0o644); err != nil {
		t.Fatal(err)
	}
	m = shakeManifest(t, prog, host)
	if v := manifestKey(t, m, "needs-eval"); v != "true" {
		t.Errorf("undeclared: needs-eval=%s, want true: read is an eval entry point unless declared data", v)
	}
	if strings.Contains(m, "read-data=") {
		t.Errorf("undeclared: wrote a read-data= key:\n%s", m)
	}
}

