package main

import (
	"bytes"
	"errors"
	"maps"
	"os"
	"os/exec"
	"path/filepath"
	"regexp"
	"runtime"
	"slices"
	"strconv"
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
		{"mutual recursion", `(defun f (X) (g X)) (defun g (X) (f X)) (f 1)`, ""},
		{"thaw", `(thaw (freeze 1))`, ""},
		{"reserved name as data", `(cons run (cons string ()))`, ""},
		{"own failure", `(defun f (X) (shen.f-error f))`, ""},
		{"curried", `(defun f (G) ((G 1) 2))`, ""},
		{"constant", `(value *stinput*)`, ""},
		{"signature", `(defun f (X) X) (declare f (cons number (cons --> ())))`, ""},
		{"nested signature", `(declare f (cons (cons list (cons A ())) (cons --> (cons A ())))) (defun f (X) X)`, ""},
		{"string is not a name", `(cn "reverse" "eval-kl")`, ""},

		{"signature that is a call", `(defun f (X) X) (declare f (string --> string))`, "REFUSED top: kernel: declare"},
		{"signature with a call", `(defun f (X) X) (declare f (cons (string) ()))`, "REFUSED top: kernel: declare"},
		{"dotted signature", `(defun f (X) X) (declare f (cons number -->))`, "REFUSED top: kernel: declare"},
		{"kernel signature", `(declare append (cons number ()))`, "REFUSED top: kernel: declare"},
		{"two signatures", `(defun f (X) X) (declare f number) (declare f string)`, "REFUSED top: kernel: declare"},
		{"nested declare", `(defun f (X) X) (if true (declare f number) 1)`, "REFUSED top: kernel: declare"},

		{"own name", `(defun f (X) X) (cons f ())`, "REFUSED top: name-as-value: f"},
		{"called early", `(f 1) (defun f (X) X)`, "REFUSED top: called-before-definition: f"},
		{"called early through another", `(defun f (X) (g X)) (f 1) (defun g (X) X)`, "REFUSED top: called-before-definition: g"},
		{"reserved name", `(defun run (X) X)`, "REFUSED run: redefines: run"},
		{"true", `(defun true (X) X)`, "REFUSED true: redefines: true"},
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
		{"computed set", `(set (hd ()) 1)`, "REFUSED top: global: set"},
		{"computed inner set", `(set a 1) (defun f (X) (set (hd X) 1))`, "REFUSED f: global: set"},
		{"computed value", `(value (hd ()))`, "REFUSED top: global: value"},
		{"constant write", `(set *hush* true)`, "REFUSED top: global: *hush*"},
		{"unknown", `(nowhere 1)`, "REFUSED top: unknown: nowhere"},

		{"unknown by name", `((fn nowhere) 1)`, "REFUSED top: unknown: nowhere"},
		{"computed name", `(defun f (X) ((fn X) 1))`, "REFUSED f: kernel: fn"},

		{"redefined kernel", `(defun append (X Y) X)`, "REFUSED append: redefines: append"},
		{"redefined primitive", `(defun + (X Y) X)`, "REFUSED +: redefines: +"},
		{"assignment", `(set a 1) (value a)`, ""},
		{"computed assignment", `(defun f (X) (+ X 1)) (set a (f 1)) (set b (value a)) (value b)`, ""},
		{"read in a function", `(defun f () (value a)) (set a 1) (f)`, ""},
		{"assigned twice", `(set a 1) (set a (+ (value a) 1)) (value a)`, ""},
		{"function in a global", `(set a (lambda X (+ X 1))) ((value a) 1)`, ""},
		{"global name as data", `(set a 1) (cons a ())`, ""},

		{"read early", `(value a) (set a 1)`, "REFUSED top: read-before-assignment: a"},
		{"read early in itself", `(set a (value a))`, "REFUSED top: read-before-assignment: a"},
		{"read early in a function", `(defun f () (value a)) (defun g () (f)) (g) (set a 1)`, "REFUSED top: read-before-assignment: a"},
		{"read early after a good call", `(defun f () 1) (set b (f)) (defun g () (value a)) (g) (set a 1)`, "REFUSED top: read-before-assignment: a"},
		{"call early in an assignment", `(set a (f)) (defun f () 1)`, "REFUSED top: called-before-definition: f"},
		{"never assigned", `(defun f () (value a))`, "REFUSED f: not-assigned-at-top: a"},
		{"assignment in a function", `(set a 1) (defun f (X) (set a X)) (f 2)`, ""},
		{"assignment in an expression", `(set a 1) (if true (set a 2) 3)`, ""},
		{"assignment in a closure", `(set a 1) ((lambda X (set a (+ X (value a)))) 2)`, ""},
		{"function result assigned", `(set a 1) (defun f (X) (set a (lambda Y X))) ((f 1) 2)`, ""},
		{"only assigned in a function", `(defun f () (set a 1)) (f) (value a)`, "REFUSED f: not-assigned-at-top: a"},
		{"assigned in a function first", `(defun f () (set a 1)) (f) (value a) (set a 2)`, "REFUSED top: read-before-assignment: a"},
		{"early read in an inner assignment", `(set b 1) (defun f () (set b (value a))) (f) (set a 2)`, "REFUSED top: read-before-assignment: a"},
		{"local assigned", `(set X 1) (defun f (X) (set X 2))`, "REFUSED f: global: X"},
		{"function name in an inner assignment", `(set a 1) (defun f () (set a reverse))`, "REFUSED f: name-as-value: reverse"},
		{"kernel global in a function", `(defun f () (set *hush* true))`, "REFUSED f: global: *hush*"},
		{"inner set of three", `(set a 1) (defun f () (set a 1 2))`, "REFUSED f: global: a"},
		{"assignment in an assignment", `(set a (set b 1))`, "REFUSED top: not-assigned-at-top: b"},
		{"local of the same name", `(set X 1) (defun f (X) (value X))`, "REFUSED f: global: X"},
		{"computed name of an own global", `(set a 1) (value (hd (cons a ())))`, "REFUSED top: global: value"},
		{"function name assigned", `(defun f (X) X) (set f 1)`, "REFUSED top: global: f"},
		{"later function name assigned", `(set f 1) (defun f (X) X)`, "REFUSED top: global: f"},
		{"function name in a global", `(set a reverse)`, "REFUSED top: name-as-value: reverse"},
		{"kernel global", `(set *macros* ())`, "REFUSED top: global: *macros*"},
		{"kernel global read", `(value *version*)`, "REFUSED top: global: *version*"},
		{"port global", `(set *argv* ())`, "REFUSED top: global: *argv*"},
		{"internal name", `(set shen-jit.*entry* 1)`, "REFUSED top: global: shen-jit.*entry*"},
		{"number assigned", `(set 1 2)`, "REFUSED top: global: 1"},
		{"string assigned", `(set "a" 2)`, "REFUSED top: global"},
		{"true assigned", `(set true 2)`, "REFUSED top: global: true"},
		{"short set", `(set a)`, "REFUSED top: not-assigned-at-top: a"},

		{"number defined", `(defun 3 (X) X)`, "REFUSED 3: redefines: 3"},
		{"string defined", `(defun "f" (X) X)`, "REFUSED \"f\": redefines"},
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
	v, err := closedCheck([]byte(`(defun f (X) (intern X)) (intern "a") (intern "b") (f "x") (eval 0)`))
	if err != nil {
		t.Fatal(err)
	}
	want := []string{"REFUSED f: primitive: intern", "REFUSED top: primitive: intern", "REFUSED top: kernel: eval (eval: primitive: eval-kl)"}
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
	if thaw, err := closedCheck([]byte(`(thaw (freeze 1))`)); err != nil || !slices.Equal(thaw.Kernel, []string{"thaw"}) {
		t.Errorf("thaw needs %v, %v", thaw.Kernel, err)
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
	accepted := strings.Fields("fib hello init-order-ok joy-sum parity partial stdin-sum typed-unsigned")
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
	var kernel []string
	if mode == "full" {
		kernel, _ = filepath.Glob("KLambda/" + closedKernelVersion + "/*.kl")
	} else {
		kernel = []string{filepath.Join(filepath.Dir(path), "kernel.kl")}
	}
	for _, file := range kernel {
		data, err := os.ReadFile(file)
		if err != nil {
			os.Exit(8)
		}
		if name, ok := strings.CutPrefix(mode, "without "); ok {
			data = bytes.Replace(data, []byte("(defun "+name+" "), []byte("(defun removed "), 1)
		}
		load(vm, data)
	}
	checked(kl.Call(vm, kl.PrimFunc(kl.MakeSymbol("shen.initialise"))))
	load(vm, app)
	os.Exit(0)
}

// An accepted program runs on nothing but its own slice, and then reads, writes and ends as it does under the full kernel.
func TestClosedRuns(t *testing.T) {
	if testing.Short() {
		t.Skip("builds standalone CLI")
	}
	exe, err := closedExe()
	if err != nil {
		t.Fatal(err)
	}
	for _, prog := range strings.Fields("fib hello init-order-ok joy-sum parity partial stdin-sum closed/accept-globals closed/accept-state closed/accept-signature closed/accept-higher-order closed/accept-symbols closed/accept-failure closed/accept-printing closed/accept-many-clauses closed/accept-library closed/accept-errors closed/accept-numbers closed/accept-backtrack closed/accept-where-str") {
		t.Run(prog, func(t *testing.T) {
			t.Parallel()
			out := t.TempDir()
			if b, err := exec.Command(exe, "shake", "--closed", "tests/"+prog+".shen", out).CombinedOutput(); err != nil {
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
			if want, err := os.ReadFile("tests/" + prog + ".expected"); err == nil && !strings.Contains(closed, strings.TrimSpace(strings.ReplaceAll(string(want), "\r\n", "\n"))) {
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

func TestClosedExport(t *testing.T) {
	app := []byte("(declare f (cons number (cons --> (cons number ()))))\n\n(defun f (X) (+ X 1))\n\n(pr \"(a \" (stoutput))\n")
	v, err := closedCheck(app)
	if err != nil || len(v.Reasons) > 0 {
		t.Fatal(err, v.Reasons)
	}
	files, err := closedExport("p.kl", app, v)
	if err != nil {
		t.Fatal(err)
	}
	if got, want := string(files["p.kl"]), "\n\n(defun f (X) (+ X 1))\n\n(pr \"(a \" (stoutput))\n"; got != want {
		t.Errorf("program %q, want %q", got, want)
	}
	// Every definition is the pinned source's own text, or a replacement.
	source := slices.Clone(closedRuntime)
	paths, _ := filepath.Glob("KLambda/" + closedKernelVersion + "/*.kl")
	for _, path := range paths {
		data, err := os.ReadFile(path)
		if err != nil {
			t.Fatal(err)
		}
		source = append(source, data...)
	}
	kernel := files["kernel.kl"]
	spans, err := closedForms(kernel)
	if err != nil || len(spans) != len(v.Kernel)+1 {
		t.Fatalf("%d forms for %d functions: %v", len(spans), len(v.Kernel), err)
	}
	for _, s := range spans[:len(spans)-1] {
		if !bytes.Contains(source, kernel[s[0]:s[1]]) {
			t.Errorf("not kernel source: %s", kernel[s[0]:s[1]])
		}
	}
	text := string(files["yggdrasil.manifest.txt"])
	for _, line := range []string{"manifest-version=4", "kernel-version=43.9", "kernel=kernel.kl", "init=shen.initialise", "user=p.kl", "fn=f 1", "primitive=+", "primitive-optional=write-string", "needs-eval=false", "reaches=write", "cannot-reach=eval", "cannot-reach=file", "profile=closed"} {
		if !slices.Contains(strings.Split(text, "\n"), line) {
			t.Errorf("manifest has no %s", line)
		}
	}
	if _, err := kl.ReadForms(bytes.NewReader(files["yggdrasil.manifest"])); err != nil {
		t.Error(err)
	}
	if _, err := closedExport("p.kl", app, closedVerdict{Reasons: []string{"x"}}); err == nil {
		t.Error("exported a refused program")
	}
	if _, err := closedExport("kernel.kl", app, v); err == nil {
		t.Error("the program would overwrite the kernel")
	}
}

// Even a program that needs no kernel function gets an initialiser that runs.
func TestClosedExportInitialiser(t *testing.T) {
	files, err := closedExport("p.kl", []byte("(defun f (X) X)"), closedVerdict{})
	if err != nil {
		t.Fatal(err)
	}
	if !bytes.Contains(files["kernel.kl"], []byte("(defun do ")) {
		t.Fatalf("shen.initialise calls do, which is missing:\n%s", files["kernel.kl"])
	}
}

func TestClosedShakeCommand(t *testing.T) {
	if testing.Short() {
		t.Skip("builds standalone CLI")
	}
	exe, err := closedExe()
	if err != nil {
		t.Fatal(err)
	}
	out := filepath.Join(t.TempDir(), "out")
	err = exec.Command(exe, "shake", "--closed", "tests/closed/refuse-tuple.shen", out).Run()
	if err == nil {
		t.Fatal("refused program exited 0")
	}
	if _, err := os.Lstat(out); !os.IsNotExist(err) {
		t.Fatal("a refusal left something behind")
	}
	for range 2 { // a second run replaces the first
		if b, err := exec.Command(exe, "shake", "--closed", "tests/hello.shen", out).CombinedOutput(); err != nil {
			t.Fatalf("%v %s", err, b)
		}
	}
	if err := exactFiles(out, []string{"kernel.kl", "hello.kl", "yggdrasil.manifest", "yggdrasil.manifest.txt"}); err != nil {
		t.Fatal(err)
	}
}

func TestClosedMacrosComeFirst(t *testing.T) {
	for _, tc := range []struct{ src, late string }{
		{`(define f X -> X)`, ""},
		{`(defmacro a X -> X) (defmacro b X -> X) (f 1)`, ""},
		{`(f 1) (defmacro a X -> X)`, "a"},
		{`f (defmacro a X -> X)`, "a"},
		{`"f" (defmacro a X -> X)`, "a"},
		{`(defmacro a X -> X) (f 1) (defmacro b X -> X)`, "b"},
		{`(do (defmacro a X -> X) 1)`, "a"},
		{"\\\\ (f 1) \"\n\\* (g \" *\\ (defmacro a X -> X)", ""},
		{`(f "(defmacro a")`, ""},
		{"(f 1) ( defmacro\n a X -> X)", "a"},
	} {
		name, late := closedLateMacro(tc.src)
		if name != tc.late || late != (tc.late != "") {
			t.Errorf("%s: got %q %v", tc.src, name, late)
		}
	}
}

// closedBootstrap replaces the two ends of the kernel's compiler. Both must
// give the same bytes, and fail on the same programs. Each runs in a process
// of its own, over the same programs in the same order.
func TestClosedBootstrap(t *testing.T) {
	sources := map[string]string{}
	paths, _ := filepath.Glob("tests/*.shen")
	more, _ := filepath.Glob("tests/closed/*.shen")
	for _, path := range append(paths, more...) {
		data, err := os.ReadFile(path)
		if err != nil {
			t.Fatal(err)
		}
		sources[path] = string(data)
	}
	for _, x := range []string{
		`[1 | 2]`, `[1 | 2 3]`, `[X |]`, `[a [b | c] | [d]]`, `(a . b)`, `($ abc)`, `<>`, `{ } | ; : := , a:b`,
		`\* a \* b *\ c *\ x`, `\\ no newline`, `(a b`, `a)b`, `]`, `"open`, "a\x00b", "a\rb\tc",
		`"c#65;c#200;"`, `"c#;c#x"`, `"c#1114112;"`, `"c#55296;"`, `"c#99999999999999999999;"`, `"é λ 😀"`, `é`,
		`-1 +2 --3 1.5 .5 1e5 1.5e-3 1e400 007 123456789012345678901234567890 1e1e1 1.2.3 5.`, `-a +b - 1a a'b # @ !`,
		`0.1 3.14159265358979 2.5e10 9007199254740993`, `(/. X X)`, `(define fail -> 1)`, `(define f X -> (fail))`, `()`, `(@p 1 2)`,
	} {
		sources[x] = x
		sources["in "+x] = "(define q X -> X)\n(set a (cons " + x + " 1))\n"
	}
	names := slices.Sorted(maps.Keys(sources))
	if mode, dir := os.Getenv("YGG_CLOSED_MODE"), os.Getenv("YGG_CLOSED_OUT"); dir != "" {
		vm := new(kl.ControlFlow)
		if err := bootKernel(vm, closedKernelVersion); err != nil {
			t.Fatal(err)
		}
		if mode == "kernel" { // or the kernel cuts long forms
			checked(kl.Call(vm, kl.PrimFunc(kl.MakeSymbol("set")), kl.MakeSymbol("*maximum-print-sequence-size*"), kl.MakeInteger(1000000000)))
		}
		stock := kl.PrimFunc(kl.MakeSymbol("read-file"))
		for i, name := range names {
			prog := filepath.Join(dir, strconv.Itoa(i)+".shen")
			if err := os.WriteFile(prog, []byte(sources[name]), 0o600); err != nil {
				t.Fatal(err)
			}
			func() {
				done := false
				defer func() {
					recover()
					if !done { // a failed run can leave part of a file, still open
						if err := os.WriteFile(filepath.Join(dir, strconv.Itoa(i)+".failed"), nil, 0o600); err != nil {
							t.Fatal(err)
						}
					}
				}()
				if mode == "kernel" {
					checked(kl.Call(new(kl.ControlFlow), kl.PrimFunc(kl.MakeSymbol("bootstrap")), kl.MakeString(prog)))
					done = true
				} else {
					kl.BindSymbolFunc(kl.MakeSymbol("read-file"), stock)
					done = closedBootstrap(prog) == nil
				}
			}()
		}
		return
	}
	dirs := map[string]string{"kernel": t.TempDir(), "closed": t.TempDir()}
	for mode, dir := range dirs {
		cmd := exec.Command(os.Args[0], "-test.run=^TestClosedBootstrap$")
		cmd.Env = append(os.Environ(), "YGG_CLOSED_MODE="+mode, "YGG_CLOSED_OUT="+dir)
		if out, err := cmd.CombinedOutput(); err != nil {
			t.Fatalf("%s: %v\n%s", mode, err, out)
		}
	}
	compiled := func(mode string, i int) ([]byte, error) {
		base := filepath.Join(dirs[mode], strconv.Itoa(i))
		if _, err := os.Stat(base + ".failed"); err == nil {
			return nil, errors.New("did not compile")
		}
		return os.ReadFile(base + ".kl")
	}
	failed := 0
	for i, name := range names {
		want, err := compiled("kernel", i)
		got, err2 := compiled("closed", i)
		if (err == nil) != (err2 == nil) || !bytes.Equal(got, want) {
			t.Errorf("%s\nclosed: %v %s\nkernel: %v %s", name, err2, got, err, want)
		}
		if err != nil {
			failed++
		}
	}
	if failed == 0 || failed > len(names)/2 {
		t.Errorf("%d of %d sources failed to compile", failed, len(names))
	}
}
