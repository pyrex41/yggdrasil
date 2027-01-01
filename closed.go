package main

import (
	"bytes"
	_ "embed"
	"errors"
	"fmt"
	"io/fs"
	"maps"
	"os"
	"path/filepath"
	"regexp"
	"runtime/debug"
	"slices"
	"strconv"
	"strings"
	"sync"
	"unicode"

	"github.com/pyrex41/shen-go/kl"
)

// The closed profile (docs/closed-profile.md) accepts pure programs that run
// without a Shen environment and refuses everything else. The rules live in
// checker/closed.shen. This file supplies the pinned kernel and the tables,
// prints the verdict, and writes the slice of an accepted program.

//go:embed checker/closed.kl
var closedImage []byte

// Definitions the profile substitutes for the kernel's own.
//
//go:embed checker/closed-runtime.kl
var closedRuntime []byte

const closedKernelVersion = "43.9"

var closedPrimitives = map[string]int{
	"+": 2, "-": 2, "*": 2, "/": 2, "<": 2, ">": 2, "<=": 2, ">=": 2, "=": 2,
	"cons": 2, "hd": 1, "tl": 1, "cons?": 1, "number?": 1, "string?": 1,
	"cn": 2, "pos": 2, "tlstr": 1, "str": 1, "string->n": 1, "n->string": 1,
	"simple-error": 1, "error-to-string": 1,
	"read-byte": 1, "write-byte": 2, "char-stream?": 1, "write-string": 2,
}

// Every other function a port supplies below the kernel.
var closedBanned = strings.Fields(`eval-kl intern type absvector absvector?
	address-> <-address open close get-time read-unit-string set value`)

var closedConstants = strings.Fields("*stinput* *stoutput* *hush* *maximum-print-sequence-size*")

type closedVerdict struct {
	Reasons []string // empty exactly when the program is accepted
	Kernel  []string // kernel functions an accepted program needs
}

func klList(rows []kl.Obj) kl.Obj {
	out := kl.Nil
	for i := len(rows) - 1; i >= 0; i-- {
		out = kl.Cons(rows[i], out)
	}
	return out
}

func klSymbols(names []string) kl.Obj {
	rows := make([]kl.Obj, len(names))
	for i, name := range names {
		rows[i] = kl.MakeSymbol(name)
	}
	return klList(rows)
}

// closedDef is one kernel definition: what the checker reads, and the exact
// source bytes it was read from, which are what the slice carries.
type closedDef struct {
	name   string
	row    kl.Obj // [Name Arity Params Body]
	source []byte
}

// closedForms splits KLambda text into its parenthesised toplevel forms. KL
// strings have no escapes, so counting parentheses outside them is exact.
func closedForms(src []byte) (spans [][2]int, err error) {
	depth, start, quoted := 0, 0, false
	for i, c := range src {
		switch {
		case c == '"':
			quoted = !quoted
		case quoted:
		case c == '(':
			if depth == 0 {
				start = i
			}
			depth++
		case c == ')':
			if depth--; depth < 0 {
				return nil, errors.New("unbalanced KLambda")
			}
			if depth == 0 {
				spans = append(spans, [2]int{start, i + 1})
			}
		}
	}
	if depth != 0 || quoted {
		return nil, errors.New("unterminated KLambda")
	}
	return spans, nil
}

func closedDefs(src []byte) (defs []closedDef, err error) {
	spans, err := closedForms(src)
	if err != nil {
		return nil, err
	}
	for _, s := range spans {
		text := src[s[0]:s[1]]
		forms, err := kl.ReadForms(bytes.NewReader(text))
		if err != nil {
			return nil, err
		}
		if len(forms) != 1 {
			return nil, errors.New("misread KLambda form")
		}
		d := kl.ListToSlice(forms[0])
		if len(d) != 4 || d[0] != kl.MakeSymbol("defun") {
			continue
		}
		row := klList([]kl.Obj{d[1], kl.MakeInteger(len(kl.ListToSlice(d[2]))), d[2], d[3]})
		defs = append(defs, closedDef{kl.GetSymbol(d[1]), row, text})
	}
	return defs, nil
}

// closedKernel returns the kernel in load order with the profile's
// replacements made.
var closedKernel = sync.OnceValues(func() ([]closedDef, error) {
	replacement := map[string]closedDef{}
	defs, err := closedDefs(closedRuntime)
	if err != nil {
		return nil, err
	}
	for _, d := range defs {
		replacement[d.name] = d
	}
	files, err := fs.Glob(embedded, "KLambda/"+closedKernelVersion+"/*.kl")
	if err != nil {
		return nil, err
	}
	var kernel []closedDef
	for _, file := range files {
		data, err := embedded.ReadFile(file)
		if err != nil {
			return nil, err
		}
		if defs, err = closedDefs(data); err != nil {
			return nil, err
		}
		for _, d := range defs {
			if sub, ok := replacement[d.name]; ok {
				delete(replacement, d.name)
				d = sub
			}
			kernel = append(kernel, d)
		}
	}
	if len(kernel) == 0 || len(replacement) != 0 {
		return nil, fmt.Errorf("kernel %s does not match the closed-profile runtime", closedKernelVersion)
	}
	return kernel, nil
})

// closedReserved reads the names the kernel refuses to let a program define
// off the initialiser that stores them:
//
//	(put shen shen.external-symbols (cons ! (cons (intern "}") ...)) ...)
var closedReserved = sync.OnceValues(func() ([]string, error) {
	data, err := embedded.ReadFile("KLambda/" + closedKernelVersion + "/init.kl")
	if err != nil {
		return nil, err
	}
	forms, err := kl.ReadForms(bytes.NewReader(data))
	if err != nil {
		return nil, err
	}
	var names []string
	var walk func(kl.Obj)
	walk = func(x kl.Obj) {
		row := closedSlice(x)
		if len(row) == 5 && row[0] == kl.MakeSymbol("put") && row[2] == kl.MakeSymbol("shen.external-symbols") {
			for cell := closedSlice(row[3]); len(cell) == 3; cell = closedSlice(cell[2]) {
				if quoted := closedSlice(cell[1]); len(quoted) == 2 && quoted[0] == kl.MakeSymbol("intern") && kl.IsString(quoted[1]) {
					names = append(names, kl.GetString(quoted[1]))
				} else if kl.IsSymbol(cell[1]) {
					names = append(names, kl.GetSymbol(cell[1]))
				}
			}
		}
		for _, y := range row {
			walk(y)
		}
	}
	walk(klList(forms))
	if !slices.Contains(names, "run") || !slices.Contains(names, "absvector") {
		return nil, errors.New("the kernel's reserved names were not found")
	}
	// The reader turns these three into values, so the walk cannot see them.
	return append(names, "true", "false", "<>"), nil
})

// closedTaken lists the globals a program may not assign: every name the
// kernel sets or reads, and two that ports add for their own use.
var closedTaken = sync.OnceValues(func() ([]string, error) {
	kernel, err := closedKernel()
	if err != nil {
		return nil, err
	}
	names := map[string]bool{"*argv*": true, "*package-path*": true}
	var walk func(kl.Obj)
	walk = func(x kl.Obj) {
		row := closedSlice(x)
		if len(row) > 1 && (row[0] == kl.MakeSymbol("set") || row[0] == kl.MakeSymbol("value")) && kl.IsSymbol(row[1]) {
			names[kl.GetSymbol(row[1])] = true
		}
		for _, y := range row {
			walk(y)
		}
	}
	for _, d := range kernel {
		walk(d.row)
	}
	if !names["*macros*"] || !names["*language*"] {
		return nil, errors.New("the kernel's globals were not found")
	}
	return slices.Sorted(maps.Keys(names)), nil
})

// closedCheck applies the rules to one program's compiled KLambda.
func closedCheck(app []byte) (v closedVerdict, err error) {
	defer func() {
		if r := recover(); r != nil {
			if obj, ok := r.(kl.Obj); ok {
				r = kl.ObjString(obj)
			}
			err = fmt.Errorf("closed checker: %v", r)
		}
	}()
	forms, err := kl.ReadForms(bytes.NewReader(app))
	if err != nil {
		return v, err
	}
	kernel, err := closedKernel()
	if err != nil {
		return v, err
	}
	reserved, err := closedReserved()
	if err != nil {
		return v, err
	}
	taken, err := closedTaken()
	if err != nil {
		return v, err
	}
	rows := make([]kl.Obj, len(kernel))
	for i, d := range kernel {
		rows[i] = d.row
	}
	var own, prims []kl.Obj
	for _, form := range forms {
		if d := closedSlice(form); len(d) == 4 && d[0] == kl.MakeSymbol("defun") && kl.IsSymbol(d[1]) {
			own = append(own, klList([]kl.Obj{d[1], kl.MakeInteger(len(closedSlice(d[2]))), d[2], d[3]}))
		}
	}
	for name, arity := range closedPrimitives {
		prims = append(prims, klList([]kl.Obj{kl.MakeSymbol(name), kl.MakeInteger(arity)}))
	}
	context := klList([]kl.Obj{klList(own), klList(prims), klList(rows), klSymbols(closedBanned), klSymbols(closedConstants), klSymbols(reserved), klSymbols(taken)})
	vm := new(kl.ControlFlow)
	kl.BindSymbolFunc(kl.MakeSymbol("hash"), kl.MakePrimitive("hash", 2, kl.PrimHash))
	load(vm, closedImage)
	result := kl.Call(vm, kl.PrimFunc(kl.MakeSymbol("yk.check")), klList(forms), context)
	checked(result)
	out := kl.ListToSlice(result)
	said := map[string]bool{}
	for _, row := range kl.ListToSlice(out[0]) {
		if reason := closedReason(kl.ListToSlice(row)); !said[reason] {
			said[reason] = true
			v.Reasons = append(v.Reasons, reason)
		}
	}
	for _, f := range kl.ListToSlice(out[1]) {
		v.Kernel = append(v.Kernel, kl.GetSymbol(f))
	}
	slices.Sort(v.Kernel)
	return v, nil
}

func closedSlice(x kl.Obj) []kl.Obj {
	if pair, _ := kl.IsPair(x); x != kl.Nil && !pair {
		return nil
	}
	return kl.ListToSlice(x)
}

// closedReason renders [Where Rule Name], or [Where kernel F In Rule Name]
// when the program is fine but a kernel function it calls is not.
func closedReason(row []kl.Obj) string {
	word := make([]string, len(row))
	for i, x := range row {
		word[i] = kl.ObjString(x)
	}
	s := fmt.Sprintf("REFUSED %s: %s: %s", word[0], word[1], word[2])
	if len(word) == 6 {
		s += fmt.Sprintf(" (%s: %s: %s)", word[3], word[4], word[5])
	}
	if word[1] == "name-as-value" {
		s += fmt.Sprintf(" -- write (fn %s) if you mean the function", word[2])
	}
	return s
}

// closedLateMacro finds the first macro that does not precede all other code.
// The export expands macros throughout the file. Full Shen expands one only in
// what follows it. The two agree when macros come first. This is a question
// about the source, which the compiled KLambda no longer answers.
func closedLateMacro(src string) (name string, late bool) {
	depth, other := 0, false
	for i := 0; i < len(src); i++ {
		rest := src[i:]
		skip := func(from int, end string) {
			if n := strings.Index(rest[from:], end); n >= 0 {
				i += from + n + len(end) - 1
			} else {
				i = len(src)
			}
		}
		switch {
		case strings.HasPrefix(rest, `\\`):
			skip(2, "\n")
		case strings.HasPrefix(rest, `\*`):
			skip(2, `*\`)
		case rest[0] == '"':
			other = other || depth == 0
			skip(1, `"`)
		case rest[0] == '(' || rest[0] == '[':
			inner := strings.TrimLeft(rest[1:], " \t\r\n")
			if word := strings.TrimPrefix(inner, "defmacro"); rest[0] == '(' && word != inner && (word == "" || strings.ContainsRune(" \t\r\n", rune(word[0]))) {
				if other || depth > 0 {
					word = strings.TrimLeft(word, " \t\r\n")
					if end := strings.IndexAny(word, " \t\r\n"); end >= 0 {
						word = word[:end]
					}
					return word, true
				}
			} else if depth == 0 {
				other = true
			}
			depth++
		case rest[0] == ')' || rest[0] == ']':
			depth--
		case depth == 0 && !strings.ContainsRune(" \t\r\n", rune(rest[0])):
			other = true
		}
	}
	return "", false
}

// closedCompile is the worker action behind closedProgram.
const closedCompile = "closed-compile"

// closedBootstrap runs the kernel's compiler on one file with its two slow
// ends replaced: reading the text and printing the result. The compiler
// itself is the kernel's. TestClosedBootstrap compares the output with the
// unmodified kernel's, byte for byte.
func closedBootstrap(prog string) error {
	debug.SetGCPercent(400) // short-lived process
	bind := func(name string, arity int, f func(*kl.ControlFlow)) kl.Obj {
		old := kl.PrimFunc(kl.MakeSymbol(name))
		kl.BindSymbolFunc(kl.MakeSymbol(name), kl.MakeNative(f, arity))
		return old
	}
	// shen-go's native version of the kernel's reader, as in its REPL. Where
	// that declines, the kernel's reader runs and gives the kernel's errors.
	process := kl.PrimFunc(kl.MakeSymbol("shen.process-sexprs"))
	var interpreted kl.Obj
	interpreted = bind("read-file", 1, func(e *kl.ControlFlow) {
		file := e.Get(1)
		if data, err := os.ReadFile(kl.GetString(file)); err == nil && !closedBadEscape(data) {
			if forms, err := kl.ShenReadSExprs(data); err == nil {
				e.TailApply(process, forms)
				return
			}
		}
		e.TailApply(interpreted, file)
	})
	// The kernel opens the file, and prints each form by this function.
	var out bytes.Buffer
	bind("shen.write-kl-h", 2, func(e *kl.ControlFlow) {
		text, ok := closedText(nil, e.Get(1))
		if !ok {
			panic(kl.MakeError("compiled code holds a value with no text"))
		}
		if bytes.HasPrefix(text, []byte("(defun fail () ")) {
			out.WriteString("(defun fail () shen.fail!)") // as the kernel does
		} else {
			out.Write(text)
			out.WriteString("\n\n")
		}
		e.Return(e.Get(1))
	})
	vm := new(kl.ControlFlow)
	file := kl.Call(vm, kl.PrimFunc(kl.MakeSymbol("bootstrap")), kl.MakeString(prog))
	checked(file)
	// The kernel writes each character as one byte, so a string holds the
	// file's bytes and not its characters.
	var raw []byte
	for _, c := range out.String() {
		if c > 255 {
			return fmt.Errorf("character %d in a string cannot be written", c)
		}
		raw = append(raw, byte(c))
	}
	return os.WriteFile(kl.GetString(file), raw, 0o600)
}

// closedBadEscape reports a character code, as in "c#955;", that is not a
// character. The kernel's reader stops there. The native one does not.
func closedBadEscape(data []byte) bool {
	for _, m := range closedEscape.FindAllSubmatch(data, -1) {
		if n, err := strconv.Atoi(string(m[1])); err != nil || n > unicode.MaxRune || n >= 0xD800 && n < 0xE000 {
			return true
		}
	}
	return false
}

var closedEscape = regexp.MustCompile(`c#([0-9]+);`)

// closedText prints compiled code as the kernel's shen.app does.
func closedText(b []byte, x kl.Obj) ([]byte, bool) {
	pair, _ := kl.IsPair(x)
	switch {
	case x == kl.Nil:
		return append(b, "()"...), true
	case kl.IsString(x):
		return append(append(append(b, '"'), kl.GetString(x)...), '"'), true
	case kl.IsSymbol(x) && kl.GetSymbol(x) == "shen.fail!":
		return append(b, "..."...), true
	case !pair:
		if !kl.IsSymbol(x) && !kl.IsNumber(x) && x != kl.True && x != kl.False {
			return b, false
		}
		return append(b, kl.GetString(kl.PrimStr(x))...), true
	}
	b = append(b, '(')
	for first, ok := true, true; x != kl.Nil; first = false {
		if !first {
			b = append(b, ' ')
		}
		if pair, _ = kl.IsPair(x); !pair { // a dotted tail
			if b, ok = closedText(append(b, "| "...), x); !ok {
				return b, false
			}
			break
		}
		if b, ok = closedText(b, kl.PrimHead(x)); !ok {
			return b, false
		}
		x = kl.PrimTail(x)
	}
	return append(b, ')'), true
}

// closedProgram compiles one source file with the kernel's own compiler and
// checks the result. It returns the compiled file's name and bytes along with
// the verdict. None of the ordinary shake runs, so none of it is trusted.
func closedProgram(prog string) (name string, app []byte, v closedVerdict, err error) {
	name = strings.TrimSuffix(filepath.Base(prog), ".shen") + ".kl"
	if strings.ContainsFunc(name, func(r rune) bool { return r < ' ' || r == '"' || r == '\\' }) {
		return "", nil, v, fmt.Errorf("unsuitable file name %q", prog)
	}
	source, err := os.ReadFile(prog)
	if err != nil {
		return "", nil, v, err
	}
	tmp, err := os.MkdirTemp("", "ygg-closed-")
	if err != nil {
		return "", nil, v, err
	}
	defer os.RemoveAll(tmp)
	// The compiler writes beside its input, so give it a copy.
	if err = os.WriteFile(filepath.Join(tmp, "program.shen"), source, 0o600); err != nil {
		return "", nil, v, err
	}
	go closedKernel() // closedCheck needs it: read it while the worker compiles
	out, err := (request{Action: closedCompile, Program: "program.shen"}).invoke(tmp, []string{"builtin"}, "")
	if err != nil {
		return "", nil, v, fmt.Errorf("the program does not compile\n%s", strings.TrimSpace(out))
	}
	if app, err = os.ReadFile(filepath.Join(tmp, "program.kl")); err != nil {
		return "", nil, v, err
	}
	if v, err = closedCheck(app); err != nil {
		return "", nil, v, err
	}
	if macro, late := closedLateMacro(string(source)); late {
		v.Reasons = append([]string{"REFUSED top: macro-after-code: " + macro}, v.Reasons...)
	}
	return name, app, v, nil
}

// The kernel's own initialiser is not in the slice. This one writes the two
// constants the port does not supply, under the name builders already call.
const closedInit = `(defun shen.initialise () (do (set *hush* false) (set *maximum-print-sequence-size* 20)))`

// closedExport returns the files of an accepted program's
// slice, in the format of docs/targets.md.
func closedExport(name string, app []byte, v closedVerdict) (map[string][]byte, error) {
	if len(v.Reasons) > 0 {
		return nil, errors.New("refused programs have no slice")
	}
	if name == "kernel.kl" {
		return nil, errors.New("a program cannot be called kernel")
	}
	defs, err := closedKernel()
	if err != nil {
		return nil, err
	}
	var kernel bytes.Buffer
	kept := 0
	for _, d := range defs {
		// shen.initialise calls do, whether or not the program does.
		if d.name == "do" || slices.Contains(v.Kernel, d.name) {
			kernel.Write(d.source)
			kernel.WriteString("\n\n")
			kept++
		}
	}
	want := len(v.Kernel)
	if !slices.Contains(v.Kernel, "do") {
		want++
	}
	if kept != want {
		return nil, fmt.Errorf("found %d of %d kernel functions", kept, want)
	}
	kernel.WriteString(closedInit + "\n")
	user, fns, err := closedUser(app)
	if err != nil {
		return nil, err
	}
	files := map[string][]byte{"kernel.kl": kernel.Bytes(), name: user}
	prims, err := closedUsed(kernel.Bytes(), user)
	if err != nil {
		return nil, err
	}
	files["yggdrasil.manifest"], files["yggdrasil.manifest.txt"] = closedManifests(name, fns, prims)
	return files, nil
}

// closedUser drops the signatures the checker skipped and copies every other
// byte. It also lists the program's functions as "name arity".
func closedUser(app []byte) (out []byte, fns []string, err error) {
	spans, err := closedForms(app)
	if err != nil {
		return nil, nil, err
	}
	from := 0
	for _, s := range spans {
		forms, err := kl.ReadForms(bytes.NewReader(app[s[0]:s[1]]))
		if err != nil || len(forms) != 1 {
			return nil, nil, errors.Join(err, errors.New("misread program form"))
		}
		switch d := closedSlice(forms[0]); {
		case len(d) == 3 && d[0] == kl.MakeSymbol("declare"):
			out = append(out, app[from:s[0]]...)
			from = s[1]
		case len(d) == 4 && d[0] == kl.MakeSymbol("defun"):
			fns = append(fns, fmt.Sprintf("%s %d", kl.GetSymbol(d[1]), len(closedSlice(d[2]))))
		}
	}
	return append(out, app[from:]...), fns, nil
}

var closedSpecial = strings.Fields("defun lambda let if cond and or freeze trap-error set value")

// closedUsed lists the primitives the slice names. Allowed ones cannot occur
// as data, so an occurrence is a call.
func closedUsed(sources ...[]byte) ([]string, error) {
	seen := map[string]bool{}
	var walk func(kl.Obj)
	walk = func(x kl.Obj) {
		if kl.IsSymbol(x) {
			seen[kl.GetSymbol(x)] = true
			return
		}
		for _, y := range closedSlice(x) {
			walk(y)
		}
	}
	for _, src := range sources {
		forms, err := kl.ReadForms(bytes.NewReader(src))
		if err != nil {
			return nil, err
		}
		for _, form := range forms {
			walk(form)
		}
	}
	var out []string
	for name := range seen {
		if _, ok := closedPrimitives[name]; ok || slices.Contains(closedSpecial, name) {
			out = append(out, name)
		}
	}
	slices.Sort(out)
	return out, nil
}

// closedManifests writes version 4 of the manifest, as yggdrasil.shen does,
// with one more key: profile=closed. Builders ignore keys they do not know.
func closedManifests(user string, fns, prims []string) (sexp, text []byte) {
	required := slices.DeleteFunc(slices.Clone(prims), func(p string) bool { return p == "write-string" })
	var optional []string
	if len(required) != len(prims) {
		optional = []string{"write-string"}
	}
	var reaches []string
	cannot := []string{"eval"}
	for _, c := range [][2]string{{"read", "read-byte"}, {"write", "write-byte"}} {
		if slices.Contains(prims, c[1]) {
			reaches = append(reaches, c[0])
		} else {
			cannot = append(cannot, c[0])
		}
	}
	cannot = append(cannot, "file", "clock")
	var s, t bytes.Buffer
	line := func(sexpKey, key, value string) {
		fmt.Fprintf(&s, "(%q %s)\n", sexpKey, value)
		fmt.Fprintf(&t, "%s=%s\n", key, strings.Trim(value, `"`))
	}
	list := func(sexpKey, key string, values []string) {
		fmt.Fprintf(&s, "(%s)\n", strings.Join(append([]string{fmt.Sprintf("%q", sexpKey)}, values...), " "))
		for _, value := range values {
			fmt.Fprintf(&t, "%s=%s\n", key, value)
		}
	}
	line("yggdrasil-manifest", "manifest-version", "4")
	line("kernel-version", "kernel-version", `"`+closedKernelVersion+`"`)
	line("kernel", "kernel", `"kernel.kl"`)
	line("init", "init", "shen.initialise")
	line("user", "user", `"`+user+`"`)
	for _, fn := range fns {
		line("fn", "fn", fn)
	}
	list("primitives", "primitive", required)
	list("primitives-optional", "primitive-optional", optional)
	list("globals", "global", []string{"*stinput*", "*stoutput*"})
	line("needs-eval", "needs-eval", "false")
	line("init-order", "init-order", "checked")
	line("computed-names", "computed-names", `"none"`)
	line("pruned-init", "pruned-init", "0")
	list("reaches", "reaches", reaches)
	list("cannot-reach", "cannot-reach", cannot)
	line("profile", "profile", `"closed"`)
	return s.Bytes(), t.Bytes()
}

// closedPublish writes the slice the way an ordinary shake does: staged
// beside its destination, then moved into place with rollback.
func closedPublish(dest string, files map[string][]byte) error {
	if err := os.MkdirAll(dest, 0o755); err != nil {
		return err
	}
	stage, err := os.MkdirTemp(dest, ".ygg-export-")
	if err != nil {
		return err
	}
	defer os.RemoveAll(stage)
	var names []string
	for name, data := range files {
		if err := os.WriteFile(filepath.Join(stage, name), data, 0o644); err != nil {
			return err
		}
		names = append(names, name)
	}
	slices.Sort(names)
	return publishExport(stage, dest, names, os.Rename)
}

// cmdClosed exits 0 when accepted, 1 when refused, 2 when it cannot tell.
func cmdClosed(mode string, args []string) int {
	usage, want := "usage: yggdrasil check --closed PROG", 1
	if mode == "shake" {
		usage, want = "usage: yggdrasil shake --closed PROG OUTDIR", 2
	}
	if len(args) != want || slices.ContainsFunc(args, func(a string) bool { return a == "" || a[0] == '-' }) {
		fmt.Fprintln(os.Stderr, usage)
		return 2
	}
	debug.SetGCPercent(400)
	name, app, v, err := closedProgram(args[0])
	if err != nil {
		fmt.Fprintln(os.Stderr, "yggdrasil: not checked:", err)
		return 2
	}
	if len(v.Reasons) > 0 {
		fmt.Fprintln(os.Stderr, strings.Join(v.Reasons, "\n"))
		return 1
	}
	fmt.Println("ACCEPTED closed profile (rules checked, equivalence unproved)")
	if mode == "check" {
		fmt.Printf("kernel functions: %d", len(v.Kernel))
		if len(v.Kernel) > 0 {
			fmt.Printf(" (%s)", strings.Join(v.Kernel, " "))
		}
		fmt.Println()
		return 0
	}
	files, err := closedExport(name, app, v)
	if err == nil {
		err = closedPublish(args[1], files)
	}
	if err != nil {
		fmt.Fprintln(os.Stderr, "yggdrasil: not written:", err)
		return 2
	}
	fmt.Printf("shaken -> %s\nkernel.kl: %d functions, %d bytes\n", args[1], len(v.Kernel), len(files["kernel.kl"]))
	return 0
}
