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
	got := cliPlan([]string{"shake", "prog.shen", "out", "--kernel", "43.7", "--prune-init"})[1:]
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

// reorderArgs moves flags (and the values of named value-flags) ahead of
// positionals so flags may appear after PROG/OUTDIR. Mirrors bifrost's helper.
func reorderArgs(args []string, valueFlags ...string) []string {
	vf := map[string]bool{}
	for _, f := range valueFlags {
		vf[f] = true
	}
	var flags, pos []string
	for i := 0; i < len(args); i++ {
		a := args[i]
		if a == "--" {
			pos = append(pos, args[i+1:]...)
			break
		}
		if strings.HasPrefix(a, "-") && a != "-" {
			flags = append(flags, a)
			name := strings.TrimLeft(a, "-")
			if eq := strings.IndexByte(name, '='); eq >= 0 {
				name = name[:eq]
			} else if vf[name] && i+1 < len(args) {
				i++
				flags = append(flags, args[i])
			}
		} else {
			pos = append(pos, a)
		}
	}
	return append(flags, pos...)
}

func TestLauncherParity(t *testing.T) {
	if image := os.Getenv("YGGDRASIL_TEST_LAUNCHER"); image != "" {
		data, err := os.ReadFile(image)
		if err != nil {
			t.Fatal(err)
		}
		launcherImage = data
		t.Run("export recovery", TestPublishRecoverySteps)
	}

	for _, tc := range []struct {
		cmd, checked string
		want         []string
	}{
		{"shake", "true", []string{"check", "shake"}},
		{"shake", "false", []string{"shake"}},
		{"check", "", []string{"check"}},
		{"why", "", []string{"why"}},
		{"facts", "", []string{"facts"}},
	} {
		if got := launcherCall("ygg.command-steps", []string{tc.cmd, tc.checked}); !reflect.DeepEqual(got, tc.want) {
			t.Fatalf("%s steps %q, want %q", tc.cmd, got, tc.want)
		}
	}
	for cmd, extra := range map[string][]string{"shake": {"kernel", "port-reads"}, "facts": {"port-reads"}, "why": {"trace"}, "check": nil} {
		spec := launcherCall("ygg.cli-spec", []string{cmd})
		if len(spec) < 10 || (len(spec)-2)%4 != 0 || !strings.HasPrefix(spec[0], "usage: yggdrasil "+cmd+" ") {
			t.Fatalf("invalid %s command specification %q", cmd, spec)
		}
		if cmd == "check" || cmd == "why" {
			var hostHelp string
			for row := spec[2:]; len(row) > 0; row = row[4:] {
				if row[0] == "host" {
					hostHelp = row[3]
				}
			}
			if !strings.Contains(hostHelp, `"node /p/shen.js"`) {
				t.Fatalf("host help lost quotes: %q", hostHelp)
			}
		}
		for _, arg := range []string{"--host", "--host=x", "---host", "-eval-style", "--kernel", "--port-reads", "--trace", "--", "-", "", "α", "--bad"} {
			for _, tail := range [][]string{nil, {"--host", "X"}, {"-y", "--", "--x"}, {"x", "--trace", "a b"}} {
				input := append([]string{"p.shen", arg}, tail...)
				want := append([]string{cmd}, reorderArgs(input, append(extra, "host", "eval-style")...)...)
				if got := cliPlan(append([]string{cmd}, input...)); !reflect.DeepEqual(got, want) {
					t.Fatalf("%q got %q want %q", input, got, want)
				}
			}
		}
	}
}

func TestGlobalValidationParity(t *testing.T) {
	for i := 0; i < 256; i++ {
		name := "a" + string(rune(i)) + "b"
		invalid := launcherCall("ygg.invalid-global", []string{"good", name, "other"})
		want := i > 127 || strings.ContainsRune("()[]{}\"'\\;`,\n\r\t ", rune(i))
		if (len(invalid) != 0) != want {
			t.Fatalf("global %q invalid=%v, want %v", name, invalid, want)
		}
	}
}

func TestHostCommand(t *testing.T) {
	dir := t.TempDir()
	t.Chdir(dir)
	cwd, err := os.Getwd()
	if err != nil {
		t.Fatal(err)
	}
	for _, name := range []string{"host", "host with spaces"} {
		if err := os.WriteFile(name, []byte("fixture"), 0700); err != nil {
			t.Fatal(err)
		}
	}
	t.Setenv("YGGDRASIL_HOST", "   ")
	t.Setenv("BIFROST_SHEN_JIT", filepath.Join(cwd, "host with spaces"))
	for input, want := range map[string][]string{
		"":                      {filepath.Join(cwd, "host with spaces")},
		"./host with spaces":    {filepath.Join(cwd, "host with spaces")},
		"./host fixed argument": {filepath.Join(cwd, "host"), "fixed", "argument"},
		"builtin":               {"builtin"},
	} {
		if got := cliHost(input); !reflect.DeepEqual(got, want) {
			t.Errorf("%q: got %q want %q", input, got, want)
		}
	}
}

func TestHostPlan(t *testing.T) {
	expr := "(print \"x\")\n"
	for style, want := range map[string][]string{
		"positional": {"driver", "(load \"yggdrasil.shen\")\n" + expr + "\n"},
		"sub":        {"eval", "-q", "-l", "yggdrasil.shen", "-e", expr},
	} {
		if got := launcherCall("ygg.host-plan", []string{style, expr}); !reflect.DeepEqual(got, want) {
			t.Errorf("%s got %q want %q", style, got, want)
		}
	}
}

func TestHostSearchOrder(t *testing.T) {
	root := t.TempDir()
	t.Chdir(root)
	root, err := os.Getwd()
	if err != nil {
		t.Fatal(err)
	}
	makeFile := func(rel string) string {
		name := filepath.Join(root, rel)
		if err := os.MkdirAll(filepath.Dir(name), 0755); err != nil {
			t.Fatal(err)
		}
		if err := os.WriteFile(name, []byte("fixture"), 0700); err != nil {
			t.Fatal(err)
		}
		return name
	}
	makeFile("caller/marker")
	t.Chdir(filepath.Join(root, "caller"))
	t.Setenv("PATH", filepath.Join(root, "bin"))
	t.Setenv("YGGDRASIL_HOST", "missing")
	t.Setenv("BIFROST_SHEN_JIT", "")
	check := func(option string, want ...string) {
		t.Helper()
		if got := cliHost(option); !reflect.DeepEqual(got, want) {
			t.Fatalf("%q got %q want %q", option, got, want)
		}
	}
	check("", "builtin")
	if defaultHost() != nil {
		t.Fatal("external discovery synthesized a host")
	}
	check("missing arg", "missing", "arg")
	suffix := ""
	if isWindows() {
		suffix = ".exe"
		t.Setenv("PATHEXT", ".exe")
	}
	check("", makeFile("bin/shen-scheme"+suffix))
	check("", makeFile("bin/shen-wasm"+suffix))
	bin := makeFile("bin/shen-jit" + suffix)
	script := makeFile("shen-wasm/scripts/shen-wasm-cli.mjs")
	tsx := makeFile("bin/tsx" + suffix)
	check("", bin)
	node := makeFile("bin/node" + suffix)
	check("", tsx, "--stack-size=4000", script)
	local := makeFile("shen-wasm/node_modules/tsx/dist/cli.mjs")
	check("", node, local, "--stack-size=4000", script)
	check("", makeFile("shen-scheme/_build/bin/shen-scheme"))
	check("", makeFile("shen-jit/build/shen-jit"))
	t.Setenv("BIFROST_SHEN_JIT", bin)
	check("", bin)
	t.Setenv("YGGDRASIL_HOST", "builtin")
	check("", "builtin")
	check(bin, bin)
}
