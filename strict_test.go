package main

import (
	"os"
	"os/exec"
	"path/filepath"
	"strings"
	"testing"
)

func TestDeletionChecker(t *testing.T) {
	full := []byte("(defun dead () 1) (defun f (X) X)")
	for _, tc := range []struct {
		name, red, app string
		ok             bool
	}{
		{"unused", "(defun f (X) X)", "(pr \"hello\" (stoutput))", true},
		{"changed", "(defun f (X) 0)", "(stoutput)", false},
		{"dynamic", "(defun f (X) X)", "(eval-kl 0)", false},
		{"overapply", "(defun f (X) X)", "(hd 1 2)", false},
		{"mentioned", "(defun f (X) X)", "(cons dead ())", false},
		{"missing", "", "(stoutput)", false},
	} {
		t.Run(tc.name, func(t *testing.T) {
			err := validateDeletion(full, []byte(tc.red), []byte(tc.app), []string{"dead"})
			if (err == nil) != tc.ok {
				t.Fatalf("unexpected result %v", err)
			}
		})
	}
	if validateDeletion([]byte("(defun dead () 1) (defun f () (dead))"), []byte("(defun f () (dead))"), []byte("(stoutput)"), []string{"dead"}) == nil {
		t.Fatal("deleted referenced function")
	}
}

func TestStrictBundle(t *testing.T) {
	if testing.Short() {
		t.Skip("builds standalone CLI")
	}
	tmp := t.TempDir()
	exe := filepath.Join(tmp, "yg.exe")
	if b, err := exec.Command("go", "build", "-o", exe, ".").CombinedOutput(); err != nil {
		t.Fatalf("%v %s", err, b)
	}
	bundle := filepath.Join(tmp, "bundle")
	if b, err := exec.Command(exe, "shake", "--strict", "tests/fib.shen", bundle).CombinedOutput(); err != nil {
		t.Fatalf("%v %s", err, b)
	}
	if err := strictBundle(bundle, false, false); err != nil {
		t.Fatal(err)
	}
	for _, name := range []string{"certificate.kl", "contract.kl", "reduced/kernel.kl", "full/kernel.kl", "reduced/fib.kl", "reduced/yggdrasil.manifest.txt", "full/yggdrasil.manifest"} {
		path := filepath.Join(bundle, name)
		data, err := os.ReadFile(path)
		if err != nil {
			t.Fatal(err)
		}
		if err = os.WriteFile(path, append(data, ' '), 0644); err != nil {
			t.Fatal(err)
		}
		if strictBundle(bundle, false, false) == nil {
			t.Fatalf("accepted changed %s", name)
		}
		if err = os.WriteFile(path, data, 0644); err != nil {
			t.Fatal(err)
		}
	}
	bad := filepath.Join(tmp, "bad")
	if b, err := exec.Command(exe, "shake", "--strict", "tests/computed-call.shen", bad).CombinedOutput(); err == nil || !strings.Contains(string(b), "computed-names") {
		t.Fatalf("expected computed dispatch refusal: %s", b)
	}
	if _, err := os.Stat(bad); !os.IsNotExist(err) {
		t.Fatal("published refused bundle")
	}
	reader := filepath.Join(tmp, "reader.shen")
	if err := os.WriteFile(reader, []byte("(set yggdrasil.*read-data* true)\n(length (external shen))\n(read-from-string \"42\")"), 0644); err != nil {
		t.Fatal(err)
	}
	if b, err := exec.Command(exe, "shake", reader, bad, "--host", "builtin").CombinedOutput(); err == nil || !strings.Contains(string(b), "FAIL read-data") {
		t.Fatalf("expected data reader refusal: %s", b)
	}
}
