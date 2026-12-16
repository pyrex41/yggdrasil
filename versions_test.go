package main

import (
	"encoding/json"
	"fmt"
	"os"
	"path/filepath"
	"slices"
	"strconv"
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

// Frozen renderer retained for independent comparison with the Shen build.
type hostRelease struct {
	Kernel string `json:"kernel"`
	Commit string `json:"commit"`
	SHA256 string `json:"sha256,omitempty"`
}

type hostEntry struct {
	Repo     string                 `json:"repo"`
	Releases map[string]hostRelease `json:"releases"`
}

type versionTable struct {
	ManifestVersion int    `json:"manifest_version"`
	DefaultKernel   string `json:"default_kernel"`
	Kernels         map[string]struct {
		Tag    string `json:"tag"`
		Commit string `json:"commit"`
		SHA256 string `json:"sha256"`
	} `json:"kernels"`
	Hosts map[string]hostEntry `json:"hosts"`
}

func loadVersions() (versionTable, error) {
	var v versionTable
	b, err := embedded.ReadFile("versions.json")
	if err != nil {
		return v, err
	}
	if err := json.Unmarshal(b, &v); err != nil {
		return v, fmt.Errorf("versions.json: %w", err)
	}
	return v, nil
}

// versionLess orders dotted numeric versions, so 0.5 comes before 0.11.
func versionLess(a, b string) int {
	x, y := strings.Split(a, "."), strings.Split(b, ".")
	for i := 0; i < len(x) && i < len(y); i++ {
		m, errM := strconv.Atoi(x[i])
		n, errN := strconv.Atoi(y[i])
		if errM != nil || errN != nil {
			if x[i] != y[i] {
				return strings.Compare(x[i], y[i])
			}
			continue
		}
		if m != n {
			return m - n
		}
	}
	return len(x) - len(y)
}

func sortedVersions[V any](m map[string]V) []string {
	var out []string
	for k := range m {
		out = append(out, k)
	}
	slices.SortFunc(out, versionLess)
	return out
}

func referenceCatalog(t *testing.T) string {
	var result strings.Builder
	v, err := loadVersions()
	if err != nil {
		t.Fatal(err)
	}
	var hostNames []string
	for name := range v.Hosts {
		hostNames = append(hostNames, name)
	}
	slices.Sort(hostNames)

	for _, k := range sortedVersions(v.Kernels) {
		var hosts []string
		for _, name := range hostNames {
			entry := v.Hosts[name]
			for _, r := range sortedVersions(entry.Releases) {
				if entry.Releases[r].Kernel == k {
					hosts = append(hosts, fmt.Sprintf("%s %s (%s)", name, r, entry.Repo))
				}
			}
		}
		mark := ""
		if k == v.DefaultKernel {
			mark = " (default)"
		}
		fmt.Fprintf(&result, "%s%s  hosts: %s\n", k, mark, strings.Join(hosts, ", "))
	}
	return result.String()
}

func TestGeneratedCatalog(t *testing.T) {
	if want := referenceCatalog(t); want != kernelReport {
		t.Fatalf("regenerate catalog with scripts/self-host.sh --write: got %q want %q", kernelReport, want)
	}
}
