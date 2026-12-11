package main

import (
	"os"
	"path/filepath"
	"slices"
	"strings"
	"testing"
)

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
		t.Fatalf("KLambda/ holds %v, versions.json names %v (run scripts/sync-kernel.sh)", got, want)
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
	wantHosts := []string{"shen-jit", "shen-scheme", "shen-wasm"}
	gotHosts := sortedKeys(v.Hosts)
	if !slices.Equal(gotHosts, wantHosts) {
		t.Errorf("hosts = %v, want %v", gotHosts, wantHosts)
	}
	for name, entry := range v.Hosts {
		if entry.Repo == "" {
			t.Errorf("host %s has empty repo", name)
		}
		if len(entry.Releases) == 0 {
			t.Errorf("host %s has no releases", name)
		}
		for rel, info := range entry.Releases {
			if _, ok := v.Kernels[info.Kernel]; !ok {
				t.Errorf("host %s %s references unknown kernel %q", name, rel, info.Kernel)
			}
			if info.Commit == "" {
				t.Errorf("host %s %s has empty commit", name, rel)
			}
		}
	}
}

func TestCmdKernels(t *testing.T) {
	if code := run([]string{"kernels"}); code != 0 {
		t.Fatalf("yggdrasil kernels exited %d", code)
	}
}
