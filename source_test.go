package main

import (
	"os"
	"path/filepath"
	"strings"
	"testing"
)

func TestSourceBundle(t *testing.T) {
	host := checkHost(t)
	dir := t.TempDir()
	input := filepath.Join(dir, "input c#34; with spaces")
	if err := os.Mkdir(input, 0755); err != nil {
		t.Fatal(err)
	}
	write := func(name, body string) string {
		f := filepath.Join(input, name)
		if err := os.WriteFile(f, []byte(body), 0644); err != nil {
			t.Fatal(err)
		}
		return f
	}
	write("leaf.shen", "(define inc X -> (+ 1 X))")
	write("lib.shen", "(load \"leaf.shen\")\n(define twice X -> (* X 2))")
	entry := write("main.shen", "\\\\ a comment with a )\n(load \"lib.shen\")\n(output \"answer ~A~%\" (twice (inc 20)))")
	dest := filepath.Join(dir, "out.shen")
	if err := writeSource(entry, dest, host, "sub"); err != nil {
		t.Fatal(err)
	}
	if err := writeSource(entry, entry, host, "sub"); err == nil {
		t.Fatal("overwrote source")
	}
	if err := os.RemoveAll(input); err != nil {
		t.Fatal(err)
	}
	data, err := os.ReadFile(dest)
	if err != nil || strings.Contains(string(data), "(load ") {
		t.Fatalf("%s %v", data, err)
	}
	argv := append(append([]string{}, host...), "eval", "-l", dest)
	out, err := runAt(wrapExecutable(argv), dir)
	if err != nil || !strings.Contains(out, "answer 42") {
		t.Fatalf("%v: %s", err, out)
	}
}

func TestHostEvidence(t *testing.T) {
	const good = "yggdrasil-check: OK files=1 inferences=42 version=43.7"
	for _, s := range []string{good + "\n" + good, good + "\nyggdrasil-check: FAIL", "yggdrasil-check: OKAY", "yggdrasil-check: OK files=1 inferences= version=43.7"} {
		if _, ok := parseCheckOK(s); ok {
			t.Fatal(s)
		}
	}
	if v, ok := parseCheckOK("banner\r\n\t" + good + "\r\n"); !ok || v != "43.7" {
		t.Fatal(v)
	}
}

func TestRejectStaleExport(t *testing.T) {
	if os.Getenv("YGG_TEST_SILENT_HOST") == "yes" {
		os.Exit(0)
	}
	t.Setenv("YGG_TEST_SILENT_HOST", "yes")
	exe, err := os.Executable()
	if err != nil {
		t.Fatal(err)
	}
	dir := t.TempDir()
	if err := os.WriteFile(filepath.Join(dir, "kernel.kl"), []byte("old"), 0600); err != nil {
		t.Fatal(err)
	}
	if _, err := shake("tests/fib.shen", dir, []string{exe, "-test.run=^TestRejectStaleExport$", "--"}, "sub", true); err == nil {
		t.Fatal("silent host accepted an old kernel")
	}
}
