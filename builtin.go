package main

import (
	"bytes"
	_ "embed"
	"encoding/json"
	"fmt"
	"io/fs"
	"os"
	"strings"
	"sync"

	"github.com/pyrex41/shen-go/kl"
)

//go:embed generated/yggdrasil.kl
var shakerImage []byte

// A fresh worker owns each VM, including all mutable symbols and streams.
type request struct {
	Action, Program, Destination string
	Full, Prune                  bool
	Reads, Checked               []string
}

func (r request) invoke(root string, host []string, style string) (string, error) {
	if len(host) == 1 && host[0] == "builtin" {
		self, err := os.Executable()
		if err != nil {
			return "", err
		}
		data, err := json.Marshal(r)
		if err != nil {
			return "", err
		}
		return runAt([]string{self, "--shen-worker", string(data)}, root)
	}
	expr, err := r.expression()
	if err != nil {
		return "", err
	}
	argv := append([]string{}, host...)
	if style == "positional" {
		drv, done, err := driverFile("_"+r.Action+"_driver.shen", expr)
		if err != nil {
			return "", err
		}
		defer done()
		argv = append(argv, drv)
	} else {
		argv = append(argv, "eval", "-q", "-l", "yggdrasil.shen", "-e", expr)
	}
	return runAt(wrapExecutable(argv), root)
}

// Shen strings use literal backslashes. Encode embedded quotes as character
// values, never as Go escapes that the Shen reader could interpret as code.
func literal(s string) string {
	parts := strings.Split(s, "\"")
	x := "\"" + parts[len(parts)-1] + "\""
	for i := len(parts) - 2; i >= 0; i-- {
		x = `(cn "` + parts[i] + `" (cn (n->string 34) ` + x + "))"
	}
	return x
}

func (r request) expression() (string, error) {
	dest := literal(r.Destination)
	if r.Action == "why-trace" {
		dest = "(intern " + dest + ")"
	}
	reads := make([]string, len(r.Reads))
	for i, x := range r.Reads {
		reads[i] = "(intern " + literal(x) + ")"
	}
	extra := ""
	if len(r.Checked) == 2 {
		extra = " " + literal(r.Checked[0]) + " " + literal(r.Checked[1])
	}
	return fmt.Sprintf("(yggdrasil.dispatch [%s [%s] %s %t %t [%s]%s])", r.Action, literal(r.Program), dest, r.Full, r.Prune, strings.Join(reads, " "), extra), nil
}

func worker(raw string) (err error) {
	defer func() {
		if x := recover(); x != nil {
			if obj, ok := x.(kl.Obj); ok {
				x = kl.ObjString(obj)
			}
			err = fmt.Errorf("Shen worker: %v", x)
		}
	}()
	var r request
	if err = json.Unmarshal([]byte(raw), &r); err != nil {
		return err
	}
	vm := new(kl.ControlFlow)
	var versions struct {
		DefaultKernel string `json:"default_kernel"`
	}
	data, e := embedded.ReadFile("versions.json")
	if e == nil {
		e = json.Unmarshal(data, &versions)
	}
	if e != nil {
		return e
	}
	files, e := fs.Glob(embedded, "KLambda/"+versions.DefaultKernel+"/*.kl")
	if e != nil {
		return e
	}
	for _, file := range files {
		b, e := embedded.ReadFile(file)
		if e != nil {
			return e
		}
		load(vm, b)
	}
	kl.InstallKernelFast()
	checked(kl.Call(vm, kl.PrimFunc(kl.MakeSymbol("shen.initialise"))))
	load(vm, shakerImage)
	reads := kl.Nil
	for i := len(r.Reads) - 1; i >= 0; i-- {
		reads = kl.Cons(kl.MakeSymbol(r.Reads[i]), reads)
	}
	dest := kl.MakeString(r.Destination)
	if r.Action == "why-trace" {
		dest = kl.MakeSymbol(r.Destination)
	}
	boolean := func(x bool) kl.Obj {
		if x {
			return kl.True
		}
		return kl.False
	}
	args := []kl.Obj{kl.MakeSymbol(r.Action), kl.Cons(kl.MakeString(r.Program), kl.Nil), dest, boolean(r.Full), boolean(r.Prune), reads}
	for _, v := range r.Checked {
		args = append(args, kl.MakeString(v))
	}
	row := kl.Nil
	for i := len(args) - 1; i >= 0; i-- {
		row = kl.Cons(args[i], row)
	}
	checked(kl.Call(vm, kl.PrimFunc(kl.MakeSymbol("yggdrasil.dispatch")), row))
	return nil
}

func checked(v kl.Obj) {
	if kl.IsError(v) {
		panic(kl.ObjString(v))
	}
}
func load(vm *kl.ControlFlow, b []byte) {
	forms, e := kl.ReadForms(bytes.NewReader(b))
	if e != nil {
		panic(e)
	}
	for _, f := range forms {
		checked(kl.Eval(vm, f))
	}
}

//go:embed generated/cli.kl
var launcherImage []byte

// The parent only loads the small primitive-only launcher. The shaker
// runs in its own process so its global symbols cannot affect this VM.
var launcher = sync.OnceValue(func() *kl.ControlFlow {
	vm := new(kl.ControlFlow)
	load(vm, launcherImage)
	return vm
})

func cliPlan(argv []string) []string { return launcherCall("ygg.cli-plan", argv) }

func launcherCall(name string, argv []string) []string {
	vm := launcher()
	args := kl.Nil
	for i := len(argv) - 1; i >= 0; i-- {
		args = kl.Cons(kl.MakeString(argv[i]), args)
	}
	result := kl.Call(vm, kl.PrimFunc(kl.MakeSymbol(name)), args)
	checked(result)
	var plan []string
	for _, item := range kl.ListToSlice(result) {
		plan = append(plan, kl.GetString(item))
	}
	return plan
}
