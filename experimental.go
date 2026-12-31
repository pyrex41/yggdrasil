package main

import (
	"bytes"
	"context"
	"crypto/sha256"
	"embed"
	"encoding/json"
	"errors"
	"fmt"
	"io"
	"os"
	"os/exec"
	"path/filepath"
	"slices"
	"strings"
	"time"
)

// The archived main.go and strict.go are themselves inputs to clean replay.
// Intercept only explicit version selection, before the ordinary Shen launcher.
//
//go:embed verification/certificates/kernel.shen verification/foundations/bytes.shen verification/foundations/ordered.shen verification/foundations/ordered.witness verification/preservation/edits.shen verification/preservation/ledger.json verification/qualification/produce.shen tests/fib.shen experiments/observers/symbolic.shen
var experimental embed.FS

func init() {
	args := os.Args[1:]
	if len(args) < 2 || (args[0] != "shake" && args[0] != "verify") {
		return
	}
	for _, arg := range args[1:] {
		if arg == "--certificate-version" || strings.HasPrefix(arg, "--certificate-version=") {
			os.Exit(versionedCommand(args))
		}
	}
}

type v2Report struct {
	Status     string `json:"status"`
	Structural string `json:"structural"`
	Audit      string `json:"hol4_deletion"`
	Reason     string `json:"reason"`
}

func versionedCommand(args []string) int {
	r := v2Report{"REFUSED", "UNKNOWN", "UNKNOWN", "expected shake --strict --certificate-version 2 PROG NEWDIR or verify --certificate-version 2 [--hol4] [--json] DIR"}
	create := args[0] == "shake"
	valid := len(args) >= 4 && args[1] == "--certificate-version" && args[2] == "2"
	var source string
	if create {
		valid = len(args) == 6 && args[1] == "--strict" && args[2] == "--certificate-version" && args[3] == "2"
		if valid {
			source = args[4]
		}
	} else if valid {
		seen := map[string]bool{}
		for _, opt := range args[3 : len(args)-1] {
			if seen[opt] || (opt != "--json" && opt != "--hol4") {
				valid = false
			}
			seen[opt] = true
		}
	}
	if valid {
		audit := !create && slices.Contains(args[3:len(args)-1], "--hol4")
		if err := v2Replay(source, args[len(args)-1], create, audit); err != nil {
			r.Reason = err.Error()
		} else {
			r.Status = "UNKNOWN"
			r.Structural = "STRUCTURAL"
			if audit {
				r.Audit = "STRUCTURAL"
			}
			r.Reason = "experimental deletion-v2: initialization, dispatch, maximal behavior and executable refinement remain unproved"
		}
	}
	if slices.Contains(args, "--json") {
		json.NewEncoder(os.Stdout).Encode(r)
	} else {
		fmt.Fprintf(os.Stderr, "%s (ordered edits %s, HOL4 deletion %s) %s\n", r.Status, r.Structural, r.Audit, r.Reason)
	}
	return 1
}

type replayOutput struct{ bytes.Buffer }

func (b *replayOutput) Write(p []byte) (int, error) {
	if len(p) > 64*1024-b.Len() {
		return 0, errors.New("replay output budget exceeded")
	}
	return b.Buffer.Write(p)
}

func v2Read(path string) ([]byte, os.FileInfo, error) {
	st, err := os.Lstat(path)
	if err != nil {
		return nil, nil, err
	}
	if !st.Mode().IsRegular() || st.Size() > 400000 {
		return nil, nil, errors.New("invalid artifact type or length")
	}
	f, err := os.Open(path)
	if err != nil {
		return nil, nil, err
	}
	defer f.Close()
	opened, err := f.Stat()
	if err != nil || !os.SameFile(st, opened) {
		return nil, nil, errors.New("artifact identity changed")
	}
	b, err := io.ReadAll(io.LimitReader(f, 400001))
	if err != nil || int64(len(b)) != st.Size() {
		return nil, nil, errors.New("incomplete or excessive artifact")
	}
	return b, opened, nil
}

func v2Replay(source, dir string, create, audit bool) error {
	dir = filepath.Clean(dir)
	work, err := os.MkdirTemp("", "yg-v2-")
	if err != nil {
		return err
	}
	defer os.RemoveAll(work)
	files := map[string][]byte{}
	names := []string{"application", "full", "middle", "reduced", "witness", "profile", "certificate"}
	var app string
	if create {
		if _, err := os.Lstat(dir); !os.IsNotExist(err) {
			return errors.New("requires a new directory")
		}
		data, _, err := v2Read(source)
		if err != nil {
			return err
		}
		for _, p := range []string{"tests/fib.shen", "experiments/observers/symbolic.shen"} {
			known, e := experimental.ReadFile(p)
			if e == nil && bytes.Equal(data, known) {
				app = strings.TrimSuffix(filepath.Base(p), ".shen")
			}
		}
		if app == "" {
			return errors.New("unsupported application bytes")
		}
		src := filepath.Join(work, app+".shen")
		if err = os.WriteFile(src, data, 0600); err != nil {
			return err
		}
		out := filepath.Join(work, "export")
		if _, err = shakeMode(src, out, []string{"builtin"}, "sub", true, shakeOpts{full: true, kernel: "43.9"}); err != nil {
			return err
		}
		for key, name := range map[string]string{"application": app + ".kl", "full": "kernel.kl"} {
			files[key], _, err = v2Read(filepath.Join(out, name))
			if err != nil {
				return err
			}
		}
	} else {
		if err = exactFiles(dir, names); err != nil {
			return err
		}
		var seen []os.FileInfo
		for _, key := range names {
			b, st, e := v2Read(filepath.Join(dir, key))
			if e != nil {
				return e
			}
			for _, other := range seen {
				if os.SameFile(st, other) {
					return errors.New("aliased bundle members")
				}
			}
			seen = append(seen, st)
			files[key] = b
		}
	}
	var ledger map[string]struct{ Application, Full, Intermediate, Candidate string }
	raw, err := experimental.ReadFile("verification/preservation/ledger.json")
	if err != nil {
		return err
	}
	if err = json.Unmarshal(raw, &ledger); err != nil {
		return err
	}
	digest := func(key string) string { return fmt.Sprintf("%x", sha256.Sum256(files[key])) }
	for name, pin := range ledger {
		if pin.Application == digest("application") && (app == "" || app == name) {
			app = name
			break
		}
	}
	pin, ok := ledger[app]
	if !ok || pin.Application != digest("application") || pin.Full != digest("full") {
		return errors.New("unrecognized original artifact")
	}
	witness, err := experimental.ReadFile("verification/foundations/ordered.witness")
	if err != nil {
		return err
	}
	profile := []byte("deletion-v2 experimental 43.9/JIT-0.24/closed-sequential-total-global-writes " + app + "\n")
	if create {
		files["witness"] = witness
		files["profile"] = profile
	}
	if !bytes.Equal(files["profile"], profile) || !bytes.Equal(files["witness"], witness) {
		return errors.New("wrong profile or ordered witness")
	}
	for name, b := range files {
		if err = os.WriteFile(filepath.Join(work, name), b, 0600); err != nil {
			return err
		}
	}
	for _, name := range []string{"foundations/bytes.shen", "foundations/ordered.shen", "preservation/edits.shen", "qualification/produce.shen", "certificates/kernel.shen"} {
		b, e := experimental.ReadFile("verification/" + name)
		if e != nil {
			return e
		}
		if err = os.WriteFile(filepath.Join(work, filepath.Base(name)), b, 0600); err != nil {
			return err
		}
	}
	host := os.Getenv("YGGDRASIL_HOST")
	if host == "" {
		host = "shen-jit"
	}
	action := "yc.replay"
	if create {
		action = "yc.build"
	}
	ctx, cancel := context.WithTimeout(context.Background(), 30*time.Second)
	defer cancel()
	cmd := exec.CommandContext(ctx, host, "eval", "-l", "bytes.shen", "-e", fmt.Sprintf(`(do (load "ordered.shen") (load "edits.shen") (load "produce.shen") (load "kernel.shen") (%s %s))`, action, app))
	cmd.Dir = work
	var output replayOutput
	cmd.Stdout = &output
	cmd.WaitDelay = 2 * time.Second
	err = cmd.Run()
	if err != nil {
		return fmt.Errorf("native ordered replay failed: %w", err)
	}
	if !bytes.HasSuffix(output.Bytes(), []byte("\nordered-deletion\n")) {
		return errors.New("missing native structural result")
	}
	if create {
		for _, key := range []string{"middle", "reduced", "certificate"} {
			files[key], _, err = v2Read(filepath.Join(work, key))
			if err != nil {
				return err
			}
		}
	}
	id := map[string]byte{"fib": 1, "symbolic": 2}[app]
	if id == 0 || !bytes.Equal(files["certificate"], append([]byte{89, 71, 2, id, 1, 0, 2, 1, 3, 1, 2}, witness...)) {
		return errors.New("noncanonical structural certificate")
	}
	if digest("middle") != pin.Intermediate || digest("reduced") != pin.Candidate {
		return errors.New("candidate drift")
	}
	if audit {
		// The archived adapter prints a text summary. Keep stdout for JSON.
		stdout := os.Stdout
		os.Stdout = os.Stderr
		defer func() { os.Stdout = stdout }()
		return replayDeletion(files["middle"], files["reduced"])
	}
	if create {
		if err = os.Mkdir(dir, 0700); err != nil {
			return err
		}
		for _, name := range names {
			f, e := os.OpenFile(filepath.Join(dir, name), os.O_WRONLY|os.O_CREATE|os.O_EXCL, 0600)
			if e != nil {
				return e
			}
			_, err = f.Write(files[name])
			closeErr := f.Close()
			if err != nil {
				return err
			}
			if closeErr != nil {
				return closeErr
			}
		}
	}
	return nil
}
