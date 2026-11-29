package main

import (
	"os"
	"path/filepath"
	"slices"
	"strings"
	"testing"
)

// The vendored directories are what the shaker accepts, so they are exactly the
// table's kernels, and each is the kernel its name says.
func TestKernelIsVendoredForEveryVersion(t *testing.T) {
	v, err := loadVersions()
	if err != nil {
		t.Fatal(err)
	}
	dirs, err := filepath.Glob("KLambda/*/init.kl")
	if err != nil {
		t.Fatal(err)
	}
	var got []string
	for _, d := range dirs {
		got = append(got, filepath.Base(filepath.Dir(d)))
	}
	slices.SortFunc(got, versionLess)
	if want := sortedVersions(v.Kernels); !slices.Equal(got, want) {
		t.Fatalf("KLambda/ holds %v, versions.json names %v", got, want)
	}
	for _, k := range got {
		init, err := os.ReadFile(filepath.Join("KLambda", k, "init.kl"))
		if err != nil {
			t.Fatal(err)
		}
		if !strings.Contains(string(init), `(set *version* "`+k+`")`) {
			t.Errorf("KLambda/%s/init.kl does not set *version* to %q", k, k)
		}
		files, _ := filepath.Glob(filepath.Join("KLambda", k, "*.kl"))
		if len(files) != 16 {
			t.Errorf("KLambda/%s has %d .kl files, want 16", k, len(files))
		}
	}
}

func TestVersionTableIsConsistent(t *testing.T) {
	v, err := loadVersions()
	if err != nil {
		t.Fatal(err)
	}
	if _, ok := v.Kernels[v.DefaultKernel]; !ok {
		t.Errorf("default kernel %q is not in kernels", v.DefaultKernel)
	}
	builders, err := loadBuilders()
	if err != nil {
		t.Fatal(err)
	}
	for k := range v.Kernels {
		set, ok := v.Sets[k]
		if !ok {
			t.Errorf("kernel %s has no set", k)
			continue
		}
		for name, release := range set.Host {
			if v.Hosts[name][release].Kernel != k {
				t.Errorf("set %s names host %s %s, which is not a %s host", k, name, release, k)
			}
		}
		if len(set.Host) == 0 {
			t.Errorf("set %s has no host", k)
		}
		for target, row := range set.Targets {
			if _, ok := builders[target]; !ok {
				t.Errorf("set %s: unknown target %q", k, target)
			}
			switch row.Status {
			case "verified":
				if !factChecked(row.CheckedBy) || row.Rev == "" {
					t.Errorf("set %s target %s: verified needs rev and checked_by", k, target)
				}
			case "declared", "unknown":
			default:
				t.Errorf("set %s target %s: status %q", k, target, row.Status)
			}
		}
	}
}

// The pinned CI host is one the table knows.
func TestPinnedHostIsInTable(t *testing.T) {
	v, err := loadVersions()
	if err != nil {
		t.Fatal(err)
	}
	ref, err := os.ReadFile(".github/shen-jit.ref")
	if err != nil {
		t.Fatal(err)
	}
	pin := map[string]string{}
	for _, line := range strings.Split(string(ref), "\n") {
		if k, val, ok := strings.Cut(line, "="); ok && !strings.HasPrefix(line, "#") {
			pin[k] = strings.TrimSpace(val)
		}
	}
	if h := v.Hosts["shen-jit"][pin["version"]]; h.SHA256 != pin["sha256"] {
		t.Errorf(".github/shen-jit.ref pins %s %s, versions.json has %q", pin["version"], pin["sha256"], h.SHA256)
	}
}

func TestRequireKernel(t *testing.T) {
	dir := t.TempDir()
	write := func() {
		for _, name := range []string{"kernel.kl", "yggdrasil.manifest.txt"} {
			if err := os.WriteFile(filepath.Join(dir, name), []byte("kernel-version=43.4\n"), 0o644); err != nil {
				t.Fatal(err)
			}
		}
	}
	write()
	if err := requireKernel(dir, "43.4"); err != nil {
		t.Fatalf("matching kernel refused: %v", err)
	}
	if err := requireKernel(dir, "43.7"); err == nil {
		t.Fatal("a 43.4 slice satisfied --kernel 43.7")
	}
	if _, err := os.Stat(filepath.Join(dir, "kernel.kl")); !os.IsNotExist(err) {
		t.Fatal("a refused slice was left behind")
	}
}
