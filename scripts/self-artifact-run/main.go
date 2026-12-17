// Command self-artifact-run is an independent Shen-Go stage-2 smoke runner.
// It deliberately loads only the emitted KLambda files and calls a function
// from the emitted Yggdrasil user artifact.
package main

import (
	"fmt"
	"os"
	"path/filepath"
	"strings"

	"github.com/pyrex41/shen-go/kl"
)

func checked(v kl.Obj) kl.Obj {
	if kl.IsError(v) {
		panic(kl.ObjString(v))
	}
	return v
}

func list(xs ...kl.Obj) kl.Obj {
	v := kl.Nil
	for i := len(xs) - 1; i >= 0; i-- {
		v = kl.Cons(xs[i], v)
	}
	return v
}

func load(vm *kl.ControlFlow, path string) {
	b, err := os.ReadFile(path)
	if err != nil {
		panic(err)
	}
	forms, err := kl.ReadForms(strings.NewReader(string(b)))
	if err != nil {
		panic(err)
	}
	for _, form := range forms {
		checked(kl.Eval(vm, form))
	}
}

func main() {
	if len(os.Args) != 3 {
		panic("usage: self-artifact-run OUTDIR MODE")
	}
	dir, mode := os.Args[1], os.Args[2]
	if root := os.Getenv("YGGDRASIL_ARTIFACT_ROOT"); root != "" {
		if err := os.Chdir(root); err != nil {
			panic(err)
		}
	}
	vm := new(kl.ControlFlow)
	load(vm, filepath.Join(dir, "kernel.kl"))
	if mode != "seed" {
		kl.InstallKernelFast()
	}
	checked(kl.Call(vm, kl.PrimFunc(kl.MakeSymbol("shen.initialise"))))
	load(vm, filepath.Join(dir, "yggdrasil.kl"))
	out := filepath.Join(dir, "downstream")
	if err := os.Mkdir(out, 0755); err != nil {
		panic(err)
	}
	result := checked(kl.Call(vm, kl.PrimFunc(kl.MakeSymbol("yggdrasil.shake")), list(kl.MakeString("tests/fib.shen")), kl.MakeString(out)))
	fmt.Printf("downstream %s %s\n", mode, kl.ObjString(result))
}
