package main

import (
	"errors"
	"flag"
	"fmt"
	"os"
	"path/filepath"
	"strings"
)

func cmdSource(rest []string) int {
	fs := flag.NewFlagSet("source", flag.ContinueOnError)
	host := fs.String("host", "", "Shen host")
	style := fs.String("eval-style", "sub", "sub or positional")
	if fs.Parse(reorderArgs(rest, "host", "eval-style")) != nil || fs.NArg() != 2 {
		fmt.Fprintln(os.Stderr, "usage: yggdrasil source PROG OUTPUT.shen [--host HOST]")
		return 2
	}
	if err := writeSource(fs.Arg(0), fs.Arg(1), hostArgs(*host), *style); err != nil {
		fmt.Fprintln(os.Stderr, "yggdrasil:", err)
		return 1
	}
	return 0
}

func writeSource(prog, dest string, host []string, style string) error {
	if host == nil {
		host = defaultHost()
	}
	if len(host) == 0 {
		return errors.New(noHost("source"))
	}
	prog, err := filepath.Abs(prog)
	if err != nil {
		return err
	}
	if _, err = os.Stat(prog); err != nil {
		return err
	}
	root, err := yggRoot()
	if err != nil {
		return err
	}
	dir, err := os.MkdirTemp(filepath.Dir(dest), ".ygg-source-")
	if err != nil {
		return err
	}
	defer os.RemoveAll(dir)
	tmp, err := filepath.Abs(filepath.Join(dir, "bundle.shen"))
	if err != nil {
		return err
	}
	expr := fmt.Sprintf(`(do (load "compose/generated/yggdrasil.shen") (yggdrasil.source [%s] %s))`, shenString(prog), shenString(tmp))
	out, err := invokeHost(host, root, style, "source", expr)
	if err != nil {
		return err
	}
	if !strings.Contains(out, "yggdrasil-source: OK") {
		return fmt.Errorf("source export failed: %s", out)
	}
	// Publish only a completed file. Never replace the input or a dependency.
	return os.Link(tmp, dest)
}

// Shen uses c#N; escapes, including for literal c# sequences.
func shenString(s string) string {
	return "\"" + strings.NewReplacer("c#", "c#99;#", "\"", "c#34;", "\\", "c#92;", "\n", "c#10;", "\r", "c#13;").Replace(s) + "\""
}
