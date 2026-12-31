package main

import (
	"bytes"
	"crypto/sha256"
	_ "embed"
	"errors"
	"fmt"
	"os"
	"path/filepath"
	"regexp"
	"slices"
	"strings"

	"github.com/pyrex41/shen-go/kl"
)

//go:embed checker/strict.kl
var strictImage []byte

// This contract covers a single pinned full export and a closed port with
// no implicit entry points beyond shen.initialise and the user forms.
const strictKernel = "1df90740204a5bba9bd63557b6b615d15558ab7ca3abe8594f292f901843ac62"
const strictContract = "(deletion-v1 43.9 closed-port no-dynamic-dispatch)\n"

func strictCommand(args []string) error {
	if len(args) == 4 && args[0] == "shake" && args[1] == "--strict" {
		return strictShake(args[2], args[3])
	}
	if len(args) == 2 && (args[0] == "verify" || args[0] == "explain") {
		return strictBundle(args[1], false, false)
	}
	if len(args) == 3 && args[0] == "verify" && args[1] == "--hol4" {
		return strictBundle(args[2], false, true)
	}
	return errors.New("usage: shake --strict PROG NEWDIR | verify [--hol4] DIR | explain DIR")
}

func strictShake(prog, dest string) error {
	dest = filepath.Clean(dest)
	if _, err := os.Lstat(dest); !os.IsNotExist(err) {
		return errors.New("strict output requires a new directory")
	}
	tmp, err := os.MkdirTemp(filepath.Dir(dest), ".ygg-strict-")
	if err != nil {
		return err
	}
	defer os.RemoveAll(tmp)
	if _, err = shakeMode(prog, filepath.Join(tmp, "full"), []string{"builtin"}, "sub", true, shakeOpts{full: true, kernel: "43.9"}); err != nil {
		return err
	}
	if err = strictBundle(tmp, true, false); err != nil {
		return err
	}
	if err = os.Rename(tmp, dest); err != nil {
		return err
	}
	fmt.Println("CHECKED deletion-v1, KLambda proof OPEN. Bundle:", dest)
	return nil
}

func strictRead(path string) ([]byte, error) {
	st, err := os.Lstat(path)
	if err != nil {
		return nil, err
	}
	if !st.Mode().IsRegular() || st.Size() > 2<<20 {
		return nil, fmt.Errorf("unsupported file %s", path)
	}
	return os.ReadFile(path)
}

func exactFiles(dir string, want []string) error {
	st, err := os.Lstat(dir)
	if err != nil || !st.IsDir() {
		return fmt.Errorf("expected directory %s", dir)
	}
	entries, err := os.ReadDir(dir)
	if err != nil {
		return err
	}
	if len(entries) != len(want) {
		return fmt.Errorf("unexpected file count in %s", dir)
	}
	for _, e := range entries {
		if !slices.Contains(want, e.Name()) {
			return fmt.Errorf("unexpected %s", e.Name())
		}
	}
	return nil
}

func strictBundle(dir string, write, replay bool) (err error) {
	defer func() {
		if r := recover(); r != nil {
			err = fmt.Errorf("checker refused malformed input: %v", r)
		}
	}()
	full, red := filepath.Join(dir, "full"), filepath.Join(dir, "reduced")
	if write {
		if err = os.Mkdir(red, 0755); err != nil {
			return err
		}
	}
	if !write {
		if err = exactFiles(dir, []string{"full", "reduced", "certificate.kl", "contract.kl"}); err != nil {
			return err
		}
	}
	inputs := map[string][]byte{}
	read := func(name string) []byte {
		if cached, ok := inputs[name]; ok {
			return cached
		}
		data, e := strictRead(filepath.Join(full, name))
		if e != nil {
			panic(e)
		}
		inputs[name] = data
		return data
	}
	check := func(path string, b []byte) error {
		if write {
			return os.WriteFile(path, b, 0644)
		}
		actual, e := strictRead(path)
		if e != nil {
			return e
		}
		if !bytes.Equal(actual, b) {
			return fmt.Errorf("artifact mismatch: %s", filepath.Base(path))
		}
		return nil
	}
	if err = check(filepath.Join(dir, "contract.kl"), []byte(strictContract)); err != nil {
		return err
	}
	txt := read("yggdrasil.manifest.txt")
	users := regexp.MustCompile("(?m)^user=(.*)$").FindAllSubmatch(txt, -1)
	if len(users) != 1 || !regexp.MustCompile("^[a-zA-Z0-9_-]+[.]kl$").Match(users[0][1]) {
		return errors.New("expected one simple application filename")
	}
	user := string(users[0][1])
	names := []string{"kernel.kl", user, "yggdrasil.manifest.txt", "yggdrasil.manifest"}
	if err = exactFiles(full, names); err != nil {
		return err
	}
	if !write {
		if err = exactFiles(red, names); err != nil {
			return err
		}
	}
	for _, key := range []string{"kernel-version=43.9", "kernel=kernel.kl", "init=shen.initialise", "computed-names=none", "init-order=checked", "shaken=false"} {
		if !slices.Contains(strings.Split(string(txt), "\n"), key) {
			return fmt.Errorf("unsupported contract: requires %s", key)
		}
	}
	kernel, app := read("kernel.kl"), read(user)
	if fmt.Sprintf("%x", sha256.Sum256(kernel)) != strictKernel {
		return errors.New("unknown full kernel")
	}
	// Only the pinned kernel uses this exact canonical defun separator.
	parts := bytes.Split(kernel, []byte("\n\n(defun "))
	if len(parts) != 739 {
		return errors.New("unexpected kernel layout")
	}
	var kept [][]byte
	var drop []string
	for i, part := range parts {
		if i == 0 {
			part = bytes.TrimPrefix(part, []byte("(defun "))
		}
		name, _, _ := bytes.Cut(part, []byte(" "))
		if string(name) != "shen.initialise" && bytes.Count(kernel, name) == 1 && !bytes.Contains(app, name) {
			drop = append(drop, string(name))
		} else {
			kept = append(kept, part)
		}
	}
	if len(drop) == 0 {
		return errors.New("no reduction")
	}
	candidate := append([]byte("(defun "), bytes.Join(kept, []byte("\n\n(defun "))...)
	var cert strings.Builder
	fmt.Fprintf(&cert, "(deletion-v1 (delete %s)", strings.Join(drop, " "))
	for _, name := range names {
		original := read(name)
		target := original
		switch name {
		case "kernel.kl":
			target = candidate
		case "yggdrasil.manifest.txt":
			target = bytes.ReplaceAll(original, []byte("shaken=false\n"), nil)
		case "yggdrasil.manifest":
			target = bytes.ReplaceAll(original, []byte("(\"shaken\" false)\n"), nil)
		}
		if err = check(filepath.Join(red, name), target); err != nil {
			return err
		}
		fmt.Fprintf(&cert, "\n  (\"%s\" \"%x\" \"%x\")", name, sha256.Sum256(original), sha256.Sum256(target))
	}
	cert.WriteString(")\n")
	if err = check(filepath.Join(dir, "certificate.kl"), []byte(cert.String())); err != nil {
		return err
	}
	if err = validateDeletion(kernel, candidate, app, drop); err != nil {
		return err
	}
	if replay {
		if err = replayDeletion(kernel, candidate); err != nil {
			return err
		}
	}
	if !write {
		fmt.Printf("CHECKED deletion-v1, KLambda proof OPEN. Removed %d definitions (%d bytes). Initializer and application unchanged.\n%s\n", len(drop), len(kernel)-len(candidate), strings.Join(drop, ", "))
	}
	return nil
}

func validateDeletion(kernel, candidate, app []byte, drop []string) error {
	vm := new(kl.ControlFlow)
	load(vm, strictImage)
	list := func(rows []kl.Obj) kl.Obj {
		out := kl.Nil
		for i := len(rows) - 1; i >= 0; i-- {
			out = kl.Cons(rows[i], out)
		}
		return out
	}
	parse := func(b []byte) []kl.Obj {
		forms, e := kl.ReadForms(bytes.NewReader(b))
		if e != nil {
			panic(e)
		}
		return forms
	}
	var deleted, functions []kl.Obj
	seen := map[string]bool{}
	for _, name := range drop {
		deleted = append(deleted, kl.MakeSymbol(name))
	}
	forms := parse(app)
	if len(forms) == 0 {
		return errors.New("empty application")
	}
	for _, form := range forms {
		row := kl.ListToSlice(form)
		if len(row) > 0 && row[0] == kl.MakeSymbol("defun") {
			if len(row) != 4 || !kl.IsSymbol(row[1]) {
				return errors.New("invalid user definition")
			}
			name := kl.GetSymbol(row[1])
			if seen[name] || !regexp.MustCompile("^[a-z][a-zA-Z0-9?_-]*$").MatchString(name) ||
				bytes.Contains(kernel, []byte("(defun "+name+" ")) ||
				slices.Contains(strings.Fields("if cond defun and or do let set value eval eval-kl lambda freeze trap-error cons cons? hd tl cn pr stoutput simple-error"), name) {
				return fmt.Errorf("kernel override %s", name)
			}
			seen[name] = true
			functions = append(functions, list(row[1:3]))
		}
	}
	result := kl.Call(vm, kl.PrimFunc(kl.MakeSymbol("yc.validate")), list(parse(kernel)), list(parse(candidate)), list(deleted), list(forms), list(functions))
	checked(result)
	if result != kl.True {
		return errors.New("unsupported application syntax or invalid deletion certificate")
	}
	return nil
}
