package main

import (
	"bytes"
	_ "embed"
	"errors"
	"fmt"
	"io/fs"
	"os"
	"path/filepath"
	"regexp"
	"slices"
	"strings"
	"sync"

	"github.com/pyrex41/shen-go/kl"
)

// The closed profile (docs/closed-profile.md) accepts pure programs that run
// without a Shen environment and refuses everything else. The rules live in
// checker/closed.shen. This file supplies the pinned kernel and the tables,
// and prints the verdict. It builds nothing.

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

// closedKernel returns the kernel rows with the profile's replacements made.
var closedKernel = sync.OnceValues(func() (kl.Obj, error) {
	replacement := map[string]kl.Obj{}
	row := func(form kl.Obj) (string, kl.Obj) {
		d := kl.ListToSlice(form)
		return kl.GetSymbol(d[1]), klList([]kl.Obj{d[1], kl.MakeInteger(len(kl.ListToSlice(d[2]))), d[2], d[3]})
	}
	forms, err := kl.ReadForms(bytes.NewReader(closedRuntime))
	if err != nil {
		return nil, err
	}
	for _, form := range forms {
		name, r := row(form)
		replacement[name] = r
	}
	files, err := fs.Glob(embedded, "KLambda/"+closedKernelVersion+"/*.kl")
	if err != nil {
		return nil, err
	}
	var rows []kl.Obj
	for _, file := range files {
		data, err := embedded.ReadFile(file)
		if err != nil {
			return nil, err
		}
		if forms, err = kl.ReadForms(bytes.NewReader(data)); err != nil {
			return nil, err
		}
		for _, form := range forms {
			if d := kl.ListToSlice(form); len(d) != 4 || d[0] != kl.MakeSymbol("defun") {
				continue
			}
			name, r := row(form)
			if sub, ok := replacement[name]; ok {
				r = sub
				delete(replacement, name)
			}
			rows = append(rows, r)
		}
	}
	if len(rows) == 0 || len(replacement) != 0 {
		return nil, fmt.Errorf("kernel %s does not match the closed-profile runtime", closedKernelVersion)
	}
	return klList(rows), nil
})

// closedCheck applies the rules to one program's compiled KLambda.
func closedCheck(app []byte) (v closedVerdict, err error) {
	defer func() {
		if r := recover(); r != nil {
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
	var own, prims []kl.Obj
	for _, form := range forms {
		if d := closedSlice(form); len(d) == 4 && d[0] == kl.MakeSymbol("defun") && kl.IsSymbol(d[1]) {
			own = append(own, klList([]kl.Obj{d[1], kl.MakeInteger(len(closedSlice(d[2])))}))
		}
	}
	for name, arity := range closedPrimitives {
		prims = append(prims, klList([]kl.Obj{kl.MakeSymbol(name), kl.MakeInteger(arity)}))
	}
	context := klList([]kl.Obj{klList(own), klList(prims), kernel, klSymbols(closedBanned), klSymbols(closedConstants)})
	vm := new(kl.ControlFlow)
	load(vm, closedImage)
	result := kl.Call(vm, kl.PrimFunc(kl.MakeSymbol("yk.check")), klList(forms), context)
	checked(result)
	out := kl.ListToSlice(result)
	for _, reason := range kl.ListToSlice(out[0]) {
		v.Reasons = append(v.Reasons, closedReason(kl.ListToSlice(reason)))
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

// closedProgram compiles one source file with the built-in host and checks it.
// The full export is used because it is the compiler's output unaltered: none
// of the ordinary shake's analysis runs, so none of it has to be trusted here.
func closedProgram(prog string) (v closedVerdict, err error) {
	tmp, err := os.MkdirTemp("", "ygg-closed-")
	if err != nil {
		return v, err
	}
	defer os.RemoveAll(tmp)
	if _, err = shakeMode(prog, tmp, []string{"builtin"}, "sub", true, shakeOpts{kernel: closedKernelVersion, full: true}); err != nil {
		return v, err
	}
	manifest, err := os.ReadFile(filepath.Join(tmp, "yggdrasil.manifest.txt"))
	if err != nil {
		return v, err
	}
	users := regexp.MustCompile("(?m)^user=(.*)$").FindAllSubmatch(manifest, -1)
	if len(users) == 0 {
		return v, errors.New("the export names no program file")
	}
	if len(users) > 1 {
		v.Reasons = []string{"REFUSED top: files: the program loads other files"}
		return v, nil
	}
	app, err := os.ReadFile(filepath.Join(tmp, string(users[0][1])))
	if err != nil {
		return v, err
	}
	return closedCheck(app)
}

// cmdClosed exits 0 when accepted, 1 when refused, 2 when it cannot tell.
func cmdClosed(args []string) int {
	if len(args) != 1 || strings.HasPrefix(args[0], "-") {
		fmt.Fprintln(os.Stderr, "usage: yggdrasil check --closed PROG")
		return 2
	}
	v, err := closedProgram(args[0])
	if err != nil {
		fmt.Fprintln(os.Stderr, "yggdrasil: not checked:", err)
		return 2
	}
	if len(v.Reasons) > 0 {
		fmt.Fprintln(os.Stderr, strings.Join(v.Reasons, "\n"))
		return 1
	}
	fmt.Printf("ACCEPTED closed profile (rules checked, equivalence unproved, nothing built)\nkernel functions: %d", len(v.Kernel))
	if len(v.Kernel) > 0 {
		fmt.Printf(" (%s)", strings.Join(v.Kernel, " "))
	}
	fmt.Println()
	return 0
}
