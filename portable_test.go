package main

import (
	"io/fs"
	"os"
	"path/filepath"
	"reflect"
	"strings"
	"testing"
)

func TestWrapExecutableFor(t *testing.T) {
	cases := []struct {
		argv []string
		win  bool
		want []string
	}{
		{[]string{`C:\p\shen.cmd`, "x"}, true, []string{"cmd", "/c", `C:\p\shen.cmd`, "x"}},
		{[]string{`C:\p\app.exe`}, true, []string{`C:\p\app.exe`}},
		{[]string{"/x/app"}, false, []string{"/x/app"}},
	}
	for _, c := range cases {
		if got := wrapExecutableFor(c.argv, c.win); !reflect.DeepEqual(got, c.want) {
			t.Errorf("wrapExecutableFor(%v, %v) = %v, want %v", c.argv, c.win, got, c.want)
		}
	}
}

func TestFindExecutableFor(t *testing.T) {
	dir := t.TempDir()
	os.WriteFile(filepath.Join(dir, "shen.exe"), []byte("MZ"), 0o644)
	base := filepath.Join(dir, "shen")
	if got := findExecutableFor(base, true, []string{".exe"}); got != base+".exe" {
		t.Errorf("windows ext = %q", got)
	}
	if got := findExecutableFor(base, false, []string{".exe"}); got != "" {
		t.Errorf("posix must not invent .exe: %q", got)
	}
}

func TestReorderArgs(t *testing.T) {
	got := reorderArgs([]string{"prog.shen", "out", "--kernel", "43.7", "--prune-init"}, "kernel")
	want := []string{"--kernel", "43.7", "--prune-init", "prog.shen", "out"}
	if !reflect.DeepEqual(got, want) {
		t.Errorf("reorderArgs = %v, want %v", got, want)
	}
}

func TestEmbeddedTreeHasNoGeneratedCache(t *testing.T) {
	err := fs.WalkDir(embedded, ".", func(path string, d fs.DirEntry, err error) error {
		if err != nil {
			return err
		}
		if strings.Contains(path, "callgraph") || strings.HasSuffix(path, ".cache") {
			t.Errorf("generated cache file leaked into embedded FS: %s", path)
		}
		return nil
	})
	if err != nil {
		t.Fatal(err)
	}
}
