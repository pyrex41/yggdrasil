package main

import (
	"bytes"
	_ "embed"
	"encoding/json"
	"errors"
	"fmt"
	"io/fs"
	"os"
	"slices"
	"strconv"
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
	plan := launcherCall("ygg.host-plan", []string{style, expr})
	if plan[0] == "driver" {
		drv, done, err := driverFile("_"+r.Action+"_driver.shen", plan[1])
		if err != nil {
			return "", err
		}
		defer done()
		argv = append(argv, drv)
	} else {
		argv = append(argv, plan...)
	}
	return runAt(wrapExecutable(argv), root)
}

func (r request) expression() (string, error) {
	host, version := "", ""
	if len(r.Checked) == 2 {
		host, version = r.Checked[0], r.Checked[1]
	}
	args := []string{r.Action, r.Program, r.Destination, strconv.FormatBool(r.Full), strconv.FormatBool(r.Prune), host, version}
	forms := launcherCall("ygg.expression", append(args, r.Reads...))
	if len(forms) != 1 {
		return "", fmt.Errorf("invalid Shen driver for %s", r.Action)
	}
	return forms[0], nil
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
	kernel := versions.DefaultKernel
	if r.Action == closedCompile {
		kernel = closedKernelVersion
	}
	if e = bootKernel(vm, kernel); e != nil {
		return e
	}
	if r.Action == closedCompile {
		// The kernel's own compiler, with none of the shaker loaded.
		return closedBootstrap(r.Program)
	}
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

// bootKernel loads and initialises one of the embedded kernels.
func bootKernel(vm *kl.ControlFlow, version string) error {
	files, e := fs.Glob(embedded, "KLambda/"+version+"/*.kl")
	if e != nil {
		return e
	}
	// The VM specialises calls of primitives until one it has already compiled
	// a call of is redefined, and then runs slowly for good. sys.kl redefines
	// some, so it goes first, as in kl.KernelLoadOrder. The files hold only
	// definitions, so the order has no other effect.
	slices.SortStableFunc(files, func(a, b string) int {
		first := func(f string) int {
			if strings.HasSuffix(f, "/sys.kl") {
				return 0
			}
			return 1
		}
		return first(a) - first(b)
	})
	for _, file := range files {
		b, e := embedded.ReadFile(file)
		if e != nil {
			return e
		}
		load(vm, b)
	}
	kl.InstallKernelFast()
	checked(kl.Call(vm, kl.PrimFunc(kl.MakeSymbol("shen.initialise"))))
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
	return launcherLists(name, argv)
}

func launcherStrings(values []string) kl.Obj {
	xs := kl.Nil
	for i := len(values) - 1; i >= 0; i-- {
		xs = kl.Cons(kl.MakeString(values[i]), xs)
	}
	return xs
}

// Keep original OS errors for callers using errors.Is. Only the operation
// result crosses into the primitive Shen launcher.
func replaceExport(existing, names []string, step func(string, string) error) error {
	var failures []error
	io := kl.MakeNative(func(c *kl.ControlFlow) {
		args := kl.ListToSlice(c.Get(1))
		msg := ""
		if err := step(kl.GetString(args[0]), kl.GetString(args[1])); err != nil {
			failures = append(failures, err)
			msg = err.Error()
			if msg == "" {
				msg = "export operation failed"
			}
		}
		c.Return(kl.MakeString(msg))
	}, 1)
	result := kl.Call(launcher(), kl.PrimFunc(kl.MakeSymbol("ygg.save-export")), launcherStrings(existing), launcherStrings(names), kl.Nil, io)
	checked(result)
	if (kl.GetString(result) == "") != (len(failures) == 0) {
		panic("inconsistent export result")
	}
	return errors.Join(failures...)
}

func launcherLists(name string, lists ...[]string) []string {
	args := make([]kl.Obj, len(lists))
	for i, values := range lists {
		args[i] = launcherStrings(values)
	}
	result := kl.Call(launcher(), kl.PrimFunc(kl.MakeSymbol(name)), args...)
	return launcherResult(result)
}

func selectHost(option string, fallback []string) []string {
	probe := kl.MakeNative(func(c *kl.ControlFlow) {
		args := kl.ListToSlice(c.Get(1))
		c.Return(launcherStrings(probeHost(kl.GetString(args[0]), kl.GetString(args[1]))))
	}, 1)
	return launcherResult(kl.Call(launcher(), kl.PrimFunc(kl.MakeSymbol("ygg.select-host")), kl.MakeString(option), launcherStrings(fallback), probe))
}

func launcherResult(result kl.Obj) []string {
	checked(result)
	var plan []string
	for _, item := range kl.ListToSlice(result) {
		plan = append(plan, kl.GetString(item))
	}
	return plan
}
