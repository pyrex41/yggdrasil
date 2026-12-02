package main

// versions.json is the one table of what this repository supports: the kernels
// vendored under KLambda/, the stage-1 hosts that run each, and the sets of
// target releases tried against them.  The CLI embeds it, scripts/sync-kernel.sh
// and flake.nix read it, and versions_test.go holds the tree to it.

import (
	"encoding/json"
	"fmt"
	"os"
	"path/filepath"
	"slices"
	"strconv"
	"strings"
)

type versionTable struct {
	ManifestVersion int    `json:"manifest_version"`
	DefaultKernel   string `json:"default_kernel"`
	Kernels         map[string]struct {
		Tag    string `json:"tag"`
		Commit string `json:"commit"`
		SHA256 string `json:"sha256"`
	} `json:"kernels"`
	Hosts map[string]map[string]struct {
		Kernel string `json:"kernel"`
		Commit string `json:"commit"`
		SHA256 string `json:"sha256"`
	} `json:"hosts"`
	Sets map[string]struct {
		Host    map[string]string    `json:"host"`
		Targets map[string]targetRow `json:"targets"`
	} `json:"sets"`
}

// targetRow is one target release tried against one kernel's slices.
type targetRow struct {
	Repo      string `json:"repo,omitempty"` // owner/name, when not pyrex41's port
	Rev       string `json:"rev"`
	Hash      string `json:"hash,omitempty"`
	Kernel    string `json:"runtime_kernel,omitempty"`
	Status    string `json:"status"`
	CheckedBy string `json:"checked_by,omitempty"`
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
		m, _ := strconv.Atoi(x[i])
		n, _ := strconv.Atoi(y[i])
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

// kernelList names the supported kernels, for messages.
func kernelList() string {
	v, err := loadVersions()
	if err != nil {
		return "(unreadable versions.json)"
	}
	return strings.Join(sortedVersions(v.Kernels), " or ")
}

// noHost is the refusal every host-needing subcommand gives.
func noHost(cmd string) string {
	return fmt.Sprintf("no Shen host launcher found. Set $YGGDRASIL_HOST (or $BIFROST_SHEN_JIT) to a launcher on kernel %s, e.g.\n  YGGDRASIL_HOST=/path/to/shen-jit/build/shen-jit yggdrasil %s ...", kernelList(), cmd)
}

// requireKernel holds a finished shake to --kernel.  The host decides the
// kernel; the flag only asserts which one the caller meant.
func requireKernel(outdir, want string) error {
	if want == "" {
		return nil
	}
	if manifestPairs(outdir)["kernel-version="+want] {
		return nil
	}
	// Leave nothing a builder would pick up.
	names := []string{"kernel.kl", "yggdrasil.manifest", "yggdrasil.manifest.txt"}
	if users, err := manifestUserFiles(outdir); err == nil {
		names = append(names, users...)
	}
	for _, name := range names {
		os.Remove(filepath.Join(outdir, name))
	}
	return fmt.Errorf("--kernel %s: the stage-1 host runs a different kernel; set $YGGDRASIL_HOST or --host to a host on %s", want, want)
}

func cmdKernels() int {
	v, err := loadVersions()
	if err != nil {
		fmt.Fprintln(os.Stderr, "yggdrasil:", err)
		return 1
	}
	for _, k := range sortedVersions(v.Kernels) {
		var hosts []string
		for name, releases := range v.Hosts {
			for _, r := range sortedVersions(releases) {
				if releases[r].Kernel == k {
					hosts = append(hosts, name+" "+r)
				}
			}
		}
		mark := ""
		if k == v.DefaultKernel {
			mark = " (default)"
		}
		fmt.Printf("%s%s  hosts: %s\n", k, mark, strings.Join(hosts, ", "))
		targets := v.Sets[k].Targets
		var names []string
		for t := range targets {
			names = append(names, t)
		}
		slices.Sort(names)
		for _, t := range names {
			r := targets[t]
			fmt.Printf("  %-14s %-10s %s\n", t, r.Status, r.Rev)
		}
	}
	return 0
}
