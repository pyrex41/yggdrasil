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
	fs.SetOutput(os.Stderr)
	host := fs.String("host", "", "Shen host")
	style := fs.String("eval-style", "sub", "sub or positional")
	if fs.Parse(reorderArgs(rest, "host", "eval-style")) != nil || fs.NArg() != 2 {
		fmt.Fprintln(os.Stderr, "usage: yggdrasil source PROG OUTPUT.shen [--host HOST] [--eval-style sub|positional]")
		return 2
	}
	if *style != "sub" && *style != "positional" {
		fmt.Fprintf(os.Stderr, "yggdrasil source: unknown eval style %q (want sub or positional)\n", *style)
		return 2
	}
	if err := writeSource(fs.Arg(0), fs.Arg(1), selectHost(*host, nil), *style); err != nil {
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
	if len(host) == 1 && host[0] == "builtin" {
		return errors.New("source requires an external Shen host; the built-in worker does not load composed source layers")
	}
	prog, err := filepath.Abs(prog)
	if err != nil {
		return err
	}
	if info, statErr := os.Stat(prog); statErr != nil {
		return statErr
	} else if !info.Mode().IsRegular() {
		return fmt.Errorf("program is not a regular file: %s", prog)
	}
	dest, err = filepath.Abs(dest)
	if err != nil {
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
	out, err := invokeSourceHost(host, root, style, expr)
	if err != nil {
		return err
	}
	if !strings.Contains(out, "yggdrasil-source: OK") {
		return fmt.Errorf("source export failed: %s", out)
	}
	// Publish only a completed file. Never replace the input or a dependency.
	return os.Link(tmp, dest)
}

func invokeSourceHost(host []string, root, style, expr string) (string, error) {
	if len(host) == 0 {
		return "", errors.New(noHost("source"))
	}
	if style != "sub" && style != "positional" {
		return "", fmt.Errorf("unknown eval style %q", style)
	}
	plan := launcherCall("ygg.host-plan", []string{style, expr})
	if len(plan) == 0 {
		return "", errors.New("invalid Shen host plan for source")
	}
	argv := append([]string{}, host...)
	if plan[0] == "driver" {
		if len(plan) != 2 {
			return "", errors.New("invalid Shen driver plan for source")
		}
		driver, done, err := driverFile("_source_driver.shen", plan[1])
		if err != nil {
			return "", err
		}
		defer done()
		argv = append(argv, driver)
	} else {
		argv = append(argv, plan...)
	}
	out, err := runAt(wrapExecutable(argv), root)
	if err != nil {
		return out, fmt.Errorf("%s: %w\n%s", host[0], err, out)
	}
	return out, nil
}

// Shen uses c#N; escapes, including for literal c# sequences.
func shenString(s string) string {
	return "\"" + strings.NewReplacer("c#", "c#99;#", "\"", "c#34;", "\\", "c#92;", "\n", "c#10;", "\r", "c#13;").Replace(s) + "\""
}
