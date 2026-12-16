package main

// versions.json is the one table of what this repository supports: the kernels
// vendored under KLambda/ and the stage-1 Shen hosts that run them. The CLI
// embeds it, scripts/sync-kernel.sh and flake.nix read it, and versions_test.go
// holds the tree to it.

import (
	_ "embed"
	"fmt"
	"os"
	"path/filepath"
	"strings"
)

//go:embed generated/kernels.txt
var kernelReport string

func cmdKernels() int {
	fmt.Print(kernelReport)
	return 0
}

func kernelList() string {
	var names []string
	for _, line := range strings.Split(strings.TrimSpace(kernelReport), "\n") {
		name, _, _ := strings.Cut(line, " ")
		names = append(names, name)
	}
	return strings.Join(names, " or ")
}

// noHost is the refusal every host-needing subcommand gives.
func noHost(cmd string) string {
	return fmt.Sprintf("no Shen host launcher found. Set $YGGDRASIL_HOST (or --host) to one of the supported stage-1 hosts (shen-jit, shen-wasm, shen-scheme) on kernel %s, e.g.\n  YGGDRASIL_HOST=/path/to/shen-jit/build/shen-jit yggdrasil %s ...", kernelList(), cmd)
}

// requireKernel holds a finished shake to --kernel. The host decides the
// kernel; the flag only asserts which one the caller meant.
func requireKernel(outdir, want string) error {
	if want == "" {
		return nil
	}
	if manifestPairs(outdir)["kernel-version="+want] {
		return nil
	}
	names := []string{"kernel.kl", "yggdrasil.manifest", "yggdrasil.manifest.txt"}
	if users, err := manifestUserFiles(outdir); err == nil {
		names = append(names, users...)
	}
	for _, name := range names {
		os.Remove(filepath.Join(outdir, name))
	}
	return fmt.Errorf("--kernel %s: the stage-1 host runs a different kernel; set $YGGDRASIL_HOST or --host to a host on %s", want, want)
}
