package main

import (
	"bytes"
	"os"
	"os/exec"
	"path/filepath"
	"regexp"
	"runtime"
	"slices"
	"strings"
	"sync"
	"testing"

	"github.com/pyrex41/shen-go/kl"
)

// The rules, on KLambda directly. These need no compiler and no host.
func TestClosedRules(t *testing.T) {
	for _, tc := range []struct{ name, app, want string }{
		{"empty", ``, ""},
		{"call", `(defun f (X) (+ X 1)) (f 2)`, ""},
		{"kernel call", `(append (cons 1 ()) ())`, ""},
		{"map", `(map (lambda X (+ X 1)) (cons 1 ()))`, ""},
		{"print", `(pr (shen.app 1 "" shen.a) (stoutput))`, ""},
		{"own failure", `(defun f (X) (shen.f-error f))`, ""},
		{"curried", `(defun f (G) ((G 1) 2))`, ""},
		{"constant", `(value *stinput*)`, ""},
		{"signature", `(defun f (X) X) (declare f (cons number (cons --> ())))`, ""},
		{"string is not a name", `(cn "reverse" "eval-kl")`, ""},

		{"own name", `(defun f (X) X) (cons f ())`, "REFUSED top: name-as-value: f"},
		{"later name", `(cons f ()) (defun f (X) X)`, "REFUSED top: name-as-value: f"},
		{"kernel name", `(cons reverse ())`, "REFUSED top: name-as-value: reverse"},
		{"primitive name", `(cons + ())`, "REFUSED top: name-as-value: +"},
		{"banned name", `(cons eval-kl ())`, "REFUSED top: name-as-value: eval-kl"},
		{"special form name", `(cons and ())`, "REFUSED top: name-as-value: and"},
		{"name in branch", `(if true 1 (cond (true reverse)))`, "REFUSED top: name-as-value: reverse"},
		{"name as let value", `(let X reverse (X ()))`, "REFUSED top: name-as-value: reverse"},
		{"name as value argument", `(defun f (G) (G reverse))`, "REFUSED f: name-as-value: reverse"},
		{"name in handler", `(trap-error 1 (lambda E reverse))`, "REFUSED top: name-as-value: reverse"},
		{"name in frozen", `(freeze reverse)`, "REFUSED top: name-as-value: reverse"},
		{"name under computed head", `((lambda X reverse) 1)`, "REFUSED top: name-as-value: reverse"},

		{"few arguments", `(defun f (X Y) X) (f 1)`, "REFUSED top: arity: f"},
		{"many arguments", `(hd 1 2)`, "REFUSED top: arity: hd"},
		{"kernel arity", `(append ())`, "REFUSED top: arity: append"},
		{"value call of two", `(defun f (G) (G 1 2))`, "REFUSED f: malformed: value-call"},
		{"value call of none", `(defun f (G) (G))`, "REFUSED f: malformed: value-call"},

		{"eval-kl", `(eval-kl 0)`, "REFUSED top: primitive: eval-kl"},
		{"eval", `(eval 0)`, "REFUSED top: kernel: eval"},
		{"set", `(set x 1)`, "REFUSED top: global: x"},
		{"computed set", `(set (hd ()) 1)`, "REFUSED top: global: set"},
		{"computed value", `(value (hd ()))`, "REFUSED top: global: value"},
		{"constant write", `(set *hush* true)`, "REFUSED top: global: *hush*"},
		{"unknown", `(nowhere 1)`, "REFUSED top: unknown: nowhere"},

		{"unknown by name", `((fn nowhere) 1)`, "REFUSED top: unknown: nowhere"},
		{"computed name", `(defun f (X) ((fn X) 1))`, "REFUSED f: kernel: fn"},

		{"redefined kernel", `(defun append (X Y) X)`, "REFUSED append: redefines: append"},
		{"redefined primitive", `(defun + (X Y) X)`, "REFUSED +: redefines: +"},
		{"defined twice", `(defun f (X) X) (defun f (X) 1)`, "REFUSED f: redefines: f"},
		{"short defun", `(defun f (X))`, "REFUSED top: malformed: defun"},
		{"nested defun", `(if true (defun f (X) X) 1)`, "REFUSED top: malformed: defun"},
		{"short if", `(if true 1)`, "REFUSED top: malformed: if"},
		{"bad clause", `(cond (true))`, "REFUSED top: malformed: cond"},
		{"bad binder", `(lambda reverse reverse)`, "REFUSED top: malformed: reverse"},
		{"number head", `(1 2)`, "REFUSED top: malformed: application"},
	} {
		t.Run(tc.name, func(t *testing.T) {
			v, err := closedCheck([]byte(tc.app))
			if err != nil {
				// A malformed program may also be refused this way, never accepted.
				if tc.want == "" || !strings.Contains(tc.want, "malformed") {
					t.Fatal(err)
				}
				return
			}
			closedExpect(t, tc.want, v.Reasons)
		})
	}
}

func closedExpect(t *testing.T, want string, reasons []string) {
	t.Helper()
	if want == "" && len(reasons) > 0 {
		t.Fatalf("refused: %s", strings.Join(reasons, "\n"))
	}
	if want != "" && !slices.ContainsFunc(reasons, func(r string) bool { return strings.HasPrefix(r, want) }) {
		t.Fatalf("want a reason starting %q, got %q", want, reasons)
	}
}

// Every reason is reported, once each, in source order.
func TestClosedReportsEveryReason(t *testing.T) {
	v, err := closedCheck([]byte(`(defun f (X) (intern X)) (set a 1) (set a 2) (f "x") (eval 0)`))
	if err != nil {
		t.Fatal(err)
	}
	want := []string{"REFUSED f: primitive: intern", "REFUSED top: global: a", "REFUSED top: kernel: eval (eval: primitive: eval-kl)"}
	if !slices.Equal(v.Reasons, want) {
		t.Fatalf("got %q", v.Reasons)
	}
}

// Nothing the profile keeps may be one of the functions it bans.
func TestClosedKernelFunctions(t *testing.T) {
	v, err := closedCheck([]byte(`(pr (shen.app (append () ()) "" shen.a) (stoutput))`))
	if err != nil || len(v.Reasons) > 0 {
		t.Fatal(err, v.Reasons)
	}
	for _, f := range []string{"append", "pr", "shen.app", "shen.arg->str"} {
		if !slices.Contains(v.Kernel, f) {
			t.Errorf("%s missing from %v", f, v.Kernel)
		}
	}
	for _, f := range []string{"shen.vector->str", "shen.funexstring", "fn", "gensym", "read"} {
		if slices.Contains(v.Kernel, f) {
			t.Errorf("%s kept in %v", f, v.Kernel)
		}
	}
}

var closedExe = sync.OnceValues(func() (string, error) {
	dir, err := os.MkdirTemp("", "ygg-closed-test-")
	if err != nil {
		return "", err
	}
	exe := filepath.Join(dir, "yg.exe")
	out, err := exec.Command("go", "build", "-o", exe, ".").CombinedOutput()
	if err != nil {
		return "", &exec.Error{Name: string(out), Err: err}
	}
	return exe, nil
})

// The source corpus, end to end through the command line.
func TestClosedCorpus(t *testing.T) {
	if testing.Short() {
		t.Skip("builds standalone CLI")
	}
	exe, err := closedExe()
	if err != nil {
		t.Fatal(err)
	}
	accepted := strings.Fields("fib hello joy-sum partial stdin-sum typed-bad typed-ok typed-unsigned")
	files, err := filepath.Glob("tests/*.shen")
	if err != nil {
		t.Fatal(err)
	}
	fixtures, err := filepath.Glob("tests/closed/*.shen")
	if err != nil || len(fixtures) == 0 || len(files) == 0 {
		t.Fatal("no fixtures", err)
	}
	expect := regexp.MustCompile(`^\\\\ expect: (.+)`)
	slots := make(chan struct{}, runtime.GOMAXPROCS(0))
	for _, file := range append(files, fixtures...) {
		t.Run(strings.TrimSuffix(filepath.Base(file), ".shen"), func(t *testing.T) {
			t.Parallel()
			slots <- struct{}{}
			defer func() { <-slots }()
			want := "REFUSED "
			if slices.Contains(accepted, strings.TrimSuffix(filepath.Base(file), ".shen")) {
				want = "ACCEPTED"
			}
			if filepath.Base(filepath.Dir(file)) == "closed" {
				src, err := os.ReadFile(file)
				if err != nil {
					t.Fatal(err)
				}
				m := expect.FindSubmatch(src)
				if m == nil {
					t.Fatal("fixture states no expectation")
				}
				if want = strings.TrimSpace(string(m[1])); want != "ACCEPTED" {
					want = "REFUSED " + want
				}
			}
			var stdout, stderr bytes.Buffer
			cmd := exec.Command(exe, "check", "--closed", file)
			cmd.Stdout, cmd.Stderr = &stdout, &stderr
			cmd.Run()
			text, code := stdout.String(), 0
			if want != "ACCEPTED" {
				text, code = stderr.String(), 1
			}
			if filepath.Base(file) == "init-order-bad.shen" {
				// The exporter cannot compile this one, so there is no verdict.
				if got := cmd.ProcessState.ExitCode(); got != 2 || stdout.Len() > 0 {
					t.Fatalf("exit %d, want 2\n%s", got, stdout.String())
				}
				return
			}
			if got := cmd.ProcessState.ExitCode(); got != code {
				t.Fatalf("exit %d, want %d\n%s%s", got, code, stdout.String(), stderr.String())
			}
			for _, line := range strings.Split(strings.TrimSpace(stderr.String()), "\n") {
				if line != "" && !strings.HasPrefix(line, "REFUSED ") {
					t.Errorf("output that is not a reason: %q", line)
				}
			}
			if !slices.ContainsFunc(strings.Split(text, "\n"), func(l string) bool { return strings.HasPrefix(l, want) }) {
				t.Fatalf("want %q, got\n%s", want, text)
			}
		})
	}
}

// checker/closed.kl is what the built-in host compiles from closed.shen.
// UPDATE_CLOSED=1 rewrites it.
func TestClosedCheckerImage(t *testing.T) {
	if testing.Short() {
		t.Skip("builds standalone CLI")
	}
	exe, err := closedExe()
	if err != nil {
		t.Fatal(err)
	}
	out := t.TempDir()
	if b, err := exec.Command(exe, "shake", "checker/closed.shen", out, "--host", "builtin").CombinedOutput(); err != nil {
		t.Fatalf("%v %s", err, b)
	}
	fresh, err := os.ReadFile(filepath.Join(out, "closed.kl"))
	if err != nil {
		t.Fatal(err)
	}
	if os.Getenv("UPDATE_CLOSED") != "" {
		if err := os.WriteFile("checker/closed.kl", fresh, 0o644); err != nil {
			t.Fatal(err)
		}
		return
	}
	if !bytes.Equal(fresh, closedImage) {
		t.Fatal("checker/closed.kl is stale: run UPDATE_CLOSED=1 go test -run TestClosedCheckerImage .")
	}
}

// TestClosedRunHelper is the child process of TestClosedRuns. The VM's symbol
// table is global, so every run needs a process of its own.
func TestClosedRunHelper(t *testing.T) {
	mode, path := os.Getenv("YGG_CLOSED_MODE"), os.Getenv("YGG_CLOSED_APP")
	if path == "" {
		return // only meaningful as a child of TestClosedRuns
	}
	defer func() {
		if r := recover(); r != nil {
			os.Stderr.WriteString("failed\n")
			os.Exit(7)
		}
	}()
	app, err := os.ReadFile(path)
	if err != nil {
		os.Exit(8)
	}
	vm := new(kl.ControlFlow)
	if mode == "full" {
		files, _ := filepath.Glob("KLambda/" + closedKernelVersion + "/*.kl")
		for _, file := range files {
			data, err := os.ReadFile(file)
			if err != nil {
				os.Exit(8)
			}
			load(vm, data)
		}
		checked(kl.Call(vm, kl.PrimFunc(kl.MakeSymbol("shen.initialise"))))
	} else {
		v, err := closedCheck(app)
		rows, kernelErr := closedKernel()
		if err != nil || kernelErr != nil || len(v.Reasons) > 0 {
			os.Exit(8)
		}
		load(vm, []byte(`(set *hush* false) (set *maximum-print-sequence-size* 20)`))
		for _, row := range kl.ListToSlice(rows) {
			d := kl.ListToSlice(row)
			name := kl.GetSymbol(d[0])
			if slices.Contains(v.Kernel, name) && "without "+name != mode {
				checked(kl.Eval(vm, klList([]kl.Obj{kl.MakeSymbol("defun"), d[0], d[2], d[3]})))
			}
		}
	}
	load(vm, app)
	os.Exit(0)
}

// An accepted program runs on nothing but the kernel functions the checker
// lists, and then reads, writes and ends as it does under the full kernel.
func TestClosedRuns(t *testing.T) {
	if testing.Short() {
		t.Skip("builds standalone CLI")
	}
	exe, err := closedExe()
	if err != nil {
		t.Fatal(err)
	}
	for _, prog := range strings.Fields("fib hello joy-sum partial stdin-sum typed-ok closed/accept-higher-order closed/accept-symbols closed/accept-failure") {
		t.Run(prog, func(t *testing.T) {
			t.Parallel()
			out := t.TempDir()
			if b, err := exec.Command(exe, "shake", "tests/"+prog+".shen", out, "--host", "builtin").CombinedOutput(); err != nil {
				t.Fatalf("%v %s", err, b)
			}
			run := func(mode string) (string, int) {
				cmd := exec.Command(os.Args[0], "-test.run=^TestClosedRunHelper$")
				cmd.Env = append(os.Environ(), "YGG_CLOSED_MODE="+mode, "YGG_CLOSED_APP="+filepath.Join(out, filepath.Base(prog)+".kl"))
				if in, err := os.ReadFile("tests/" + prog + ".stdin"); err == nil {
					cmd.Stdin = bytes.NewReader(in)
				}
				var stdout bytes.Buffer
				cmd.Stdout = &stdout
				cmd.Run()
				return stdout.String(), cmd.ProcessState.ExitCode()
			}
			closed, code := run("closed")
			full, fullCode := run("full")
			if closed != full || code != fullCode {
				t.Fatalf("closed exit %d %q\nfull exit %d %q", code, closed, fullCode, full)
			}
			if want := map[bool]int{false: 0, true: 7}[prog == "closed/accept-failure"]; code != want || closed == "" {
				t.Fatalf("exit %d, want %d, output %q", code, want, closed)
			}
			if want, err := os.ReadFile("tests/" + prog + ".expected"); err == nil && !strings.Contains(closed, strings.TrimSpace(string(want))) {
				t.Fatalf("got %q, want %q", closed, want)
			}
			if prog == "fib" {
				// The comparison can fail: remove one listed function.
				if _, code := run("without shen.app"); code != 7 {
					t.Fatalf("ran without shen.app, exit %d", code)
				}
			}
		})
	}
}
