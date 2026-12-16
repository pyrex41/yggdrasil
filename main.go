// Command yggdrasil is a friendly CLI around the Yggdrasil Shen tree-shaker.
//
// Yggdrasil itself is a Shen program (yggdrasil.shen) that runs on a stage-1
// host Shen port (shen-jit, shen-wasm, or shen-scheme) and shakes a Shen
// program into a minimal, portable KLambda slice. This Go binary embeds the
// shaker source + the kernel KLambda slices, so it runs with no install
// (`go install` / a release binary), materialising the embedded tree to a
// cache dir on first use.
//
// Subcommands:
//
//	shake    PROG OUTDIR  emit kernel.kl + <prog>.kl + manifest
//	check    PROG         typecheck PROG under (tc +) on a live host
//	why      PROG FN      explain why FN is in the shaken slice
//	facts    PROG OUTDIR  dump Datalog EDB facts for PROG
//	kernels               list supported kernels and stage-1 hosts
package main

import (
	"crypto/sha256"
	"embed"
	"encoding/hex"
	"errors"
	"flag"
	"fmt"
	"io/fs"
	"os"
	"os/exec"
	"path/filepath"
	"runtime"
	"strings"
)

// Embedded shaker source + kernel slices + per-language primitives, so the
// binary is self-contained.
//
// The KLambda patterns are deliberately explicit rather than the directory
// `KLambda`. A bare directory pattern embeds whatever is in the WORKING TREE,
// gitignored build artifacts included -- and the derived call-graph cache used
// to land there, so it rode into the binary, into embeddedHash() (which names
// the extracted root), and into every root.
//
//go:embed generated/yggdrasil.shen versions.json
//go:embed KLambda/*/*.kl KLambda/*/LICENSE KLambda/PROVENANCE.md
//go:embed Primitives
var embedded embed.FS

// ---- cross-platform helpers (kept in sync with bifrost's copies) ----

func isWindows() bool { return runtime.GOOS == "windows" }

func pathext() []string {
	raw := os.Getenv("PATHEXT")
	if raw == "" {
		raw = ".COM;.EXE;.BAT;.CMD"
	}
	var out []string
	for _, e := range strings.Split(raw, ";") {
		if strings.TrimSpace(e) != "" {
			out = append(out, strings.ToLower(e))
		}
	}
	return out
}

func findExecutablePath(path string) string { return findExecutableFor(path, isWindows(), pathext()) }

func findExecutableFor(path string, windows bool, exts []string) string {
	if _, err := os.Stat(path); err == nil {
		return path
	}
	if windows {
		for _, ext := range exts {
			if _, err := os.Stat(path + ext); err == nil {
				return path + ext
			}
		}
	}
	return ""
}

func wrapExecutable(argv []string) []string { return wrapExecutableFor(argv, isWindows()) }

func wrapExecutableFor(argv []string, windows bool) []string {
	if windows && len(argv) > 0 {
		low := strings.ToLower(argv[0])
		switch {
		case strings.HasSuffix(low, ".bat"), strings.HasSuffix(low, ".cmd"):
			return append([]string{"cmd", "/c"}, argv...)
		case strings.HasSuffix(low, ".sh"):
			return append([]string{"sh"}, argv...)
		}
	}
	return argv
}

// embeddedHash returns a short content hash over the entire embedded tree, so
// the materialised cache is keyed by exactly what would be extracted.
func embeddedHash() (string, error) {
	h := sha256.New()
	err := fs.WalkDir(embedded, ".", func(p string, d fs.DirEntry, err error) error {
		if err != nil || d.IsDir() {
			return err
		}
		b, err := embedded.ReadFile(p)
		if err != nil {
			return err
		}
		h.Write([]byte(p))
		h.Write(b)
		return nil
	})
	if err != nil {
		return "", err
	}
	return hex.EncodeToString(h.Sum(nil))[:12], nil
}

// ---- scratch directories ----

// keepTmp reports whether the scratch directories this binary creates should
// be left on disk after a run. Nothing on the CLI surface asks for that, so
// the knob is an environment variable rather than a flag: set
// YGGDRASIL_KEEP_TMP=1 to keep a failed host invocation's driver file or a
// half-finished build's scratch tree for inspection.
func keepTmp() bool { return os.Getenv("YGGDRASIL_KEEP_TMP") != "" }

// cleanupTmp removes a directory this binary created with os.MkdirTemp,
// unless YGGDRASIL_KEEP_TMP says to keep it. Errors are ignored on purpose:
// a scratch dir that cannot be removed is not a reason to fail a run that
// otherwise produced its artifacts.
func cleanupTmp(dir string) {
	if dir == "" || keepTmp() {
		return
	}
	os.RemoveAll(dir)
}

// driverFile writes the --eval-style=positional driver -- (load
// "yggdrasil.shen") followed by the expression -- into a scratch directory
// of its own, and returns the path plus the cleanup that removes it.
//
// The driver used to be written into the artifact or facts directory, where
// it stayed behind among the outputs and was picked up by anything that
// walks that tree. It can live anywhere: every caller runs the host with
// cwd=yggRoot(), which is what the (load ...) resolves against.
//
// A directory or a write that fails is returned as an error; the caller
// reports it before the host is ever started.
func driverFile(name, expr string) (string, func(), error) {
	dir, err := os.MkdirTemp("", "yggdrasil_driver_")
	if err != nil {
		return "", func() {}, fmt.Errorf("writing the host driver: %w", err)
	}
	drv := filepath.Join(dir, name)
	if err := os.WriteFile(drv, []byte("(load \"yggdrasil.shen\")\n"+expr+"\n"), 0o644); err != nil {
		cleanupTmp(dir)
		return "", func() {}, fmt.Errorf("writing the host driver: %w", err)
	}
	return drv, func() { cleanupTmp(dir) }, nil
}

// ---- materialised root ----

// yggRoot extracts the embedded tree to a versioned cache dir (once) and returns
// its path. yggdrasil.shen + KLambda + builders must live on disk for the host
// and the stage-2 builders. The cache key hashes the WHOLE embedded tree, so any
// change to the shaker, kernel, or a builder invalidates a stale cache.
func yggRoot() (string, error) {
	ver, err := embeddedHash()
	if err != nil {
		return "", err
	}
	cache, err := os.UserCacheDir()
	if err != nil || cache == "" {
		cache = os.TempDir()
	}
	root := filepath.Join(cache, "yggdrasil-go", ver)
	sentinel := filepath.Join(root, ".ok")
	if _, err := os.Stat(sentinel); err == nil {
		return root, nil // already extracted
	}
	if err := os.MkdirAll(root, 0o755); err != nil {
		return "", err
	}
	err = fs.WalkDir(embedded, ".", func(p string, d fs.DirEntry, err error) error {
		if err != nil {
			return err
		}
		if p == "." {
			return nil
		}
		dst := filepath.Join(root, p)
		if p == "generated/yggdrasil.shen" {
			dst = filepath.Join(root, "yggdrasil.shen")
		}
		if d.IsDir() {
			return os.MkdirAll(dst, 0o755)
		}
		b, err := embedded.ReadFile(p)
		if err != nil {
			return err
		}
		mode := os.FileMode(0o644)
		if strings.HasSuffix(p, ".sh") {
			mode = 0o755
		}
		return os.WriteFile(dst, b, mode)
	})
	if err != nil {
		return "", err
	}
	os.WriteFile(sentinel, []byte(ver), 0o644)
	return root, nil
}

// ---- host (stage 1) ----

// Resolve paths before the child moves to the materialized kernel root.
// A complete file name wins over whitespace-separated fixed arguments.
func hostCommand(raw string) ([]string, bool) {
	if raw == "builtin" {
		return []string{raw}, true
	}
	parts := strings.Fields(raw)
	if len(parts) == 0 {
		return nil, false
	}
	if hit := findExecutablePath(raw); hit != "" {
		parts = []string{hit}
	}
	if hit := findExecutablePath(parts[0]); hit != "" {
		if filepath.Base(hit) == hit {
			parts[0] = hit
			return parts, true
		}
		if abs, err := filepath.Abs(hit); err == nil {
			parts[0] = abs
			return parts, true
		}
	}
	return parts, false
}

// defaultHost resolves the stage-1 host launcher argv, or nil. Preference:
// $YGGDRASIL_HOST / $BIFROST_SHEN_JIT, then sibling checkouts of the three
// supported stage-1 hosts (shen-jit, shen-wasm, shen-scheme). The host's kernel
// is the slice's kernel; yggdrasil.shen refuses one not vendored under KLambda/
// (versions.json lists them).
func defaultHost() []string {
	for _, env := range []string{"YGGDRASIL_HOST", "BIFROST_SHEN_JIT"} {
		if parts, ok := hostCommand(os.Getenv(env)); ok {
			return parts
		}
	}
	cwd, _ := os.Getwd()
	for _, rel := range []string{
		filepath.Join("..", "shen-jit", "build", "shen-jit"),
		filepath.Join("..", "shen-scheme", "_build", "bin", "shen-scheme"),
	} {
		cand, _ := filepath.Abs(filepath.Join(cwd, rel))
		if hit := findExecutablePath(cand); hit != "" {
			return []string{hit}
		}
	}
	if wasmCLI, err := filepath.Abs(filepath.Join(cwd, "..", "shen-wasm", "scripts", "shen-wasm-cli.mjs")); err == nil {
		if _, err := os.Stat(wasmCLI); err == nil {
			if node, err := exec.LookPath("node"); err == nil {
				cli := filepath.Join(filepath.Dir(filepath.Dir(wasmCLI)), "node_modules", "tsx", "dist", "cli.mjs")
				if info, err := os.Stat(cli); err == nil && info.Mode().IsRegular() {
					return []string{node, cli, "--stack-size=4000", wasmCLI}
				}
				if tsx, err := exec.LookPath("tsx"); err == nil {
					return []string{tsx, "--stack-size=4000", wasmCLI}
				}
			}
		}
	}
	for _, bin := range []string{"shen-jit", "shen-wasm", "shen-scheme"} {
		if hit, err := exec.LookPath(bin); err == nil {
			return []string{hit}
		}
	}
	return nil
}

// shakeOpts is everything the command line can say about WHICH shake to run.
type shakeOpts struct {
	kernel    string
	checked   []string
	full      bool     // --no-shake: emit the full program, not the slice
	pruneInit bool     // --prune-init: stage-4 dead-initialisation pruning
	portReads []string // --port-reads: globals a downstream runtime reads natively
}

// parsePortReads accepts only Shen symbol names before they enter the Shen
// dispatcher request. This keeps command-line data out of source syntax.
func parsePortReads(raw string) ([]string, error) {
	if raw == "" {
		return nil, nil
	}
	if strings.ContainsAny(raw, "\n\r\t") {
		return nil, fmt.Errorf("invalid --port-reads symbol list")
	}
	parts := strings.Fields(strings.ReplaceAll(raw, ",", " "))
	if invalid := launcherCall("ygg.invalid-global", parts); len(invalid) != 0 {
		return nil, fmt.Errorf("invalid --port-reads symbol %q", invalid[0])
	}
	return parts, nil
}

// only collapses a variadic shakeOpts to the single value it is allowed to
// carry. The variadic is a default argument, not a list: shake(...) and
// facts(...) keep their old five-argument form for the many callers that want
// the default, and take one shakeOpts when a caller wants something else.
func only(opts []shakeOpts) (shakeOpts, error) {
	switch len(opts) {
	case 0:
		return shakeOpts{}, nil
	case 1:
		return opts[0], nil
	default:
		return shakeOpts{}, fmt.Errorf("internal error: %d shakeOpts passed where at most one is meaningful", len(opts))
	}
}

// shake runs stage 1: shake prog into outdir. Returns outdir.
func shake(prog, outdir string, host []string, evalStyle string, quiet bool, opts ...shakeOpts) (string, error) {
	o, err := only(opts)
	if err != nil {
		return "", err
	}
	return shakeMode(prog, outdir, host, evalStyle, quiet, o)
}

// shakeMode is shake with the mode spelled out. With o.full set it calls
// (yggdrasil.shake-full ...) instead of (yggdrasil.shake ...): every kernel
// defun and the eval-capable initialiser, so the same stage-2 builder can
// build the full program A alongside the shaken A*. Everything else -- the
// host launcher, the driver file, the failure contract -- is shared, so the
// two artifacts differ by the shake and by nothing else.
func shakeMode(prog, outdir string, host []string, evalStyle string, quiet bool, o shakeOpts) (string, error) {
	if host == nil {
		host = defaultHost()
	}
	if host == nil {
		// Exit 3: nothing is wrong with the program, this machine just cannot check it.
		return "", capabilityError{message: noHost("shake")}
	}
	prog, _ = filepath.Abs(prog)
	outdir, _ = filepath.Abs(outdir)
	if _, err := os.Stat(prog); err != nil {
		return "", fmt.Errorf("program not found: %s", prog)
	}
	if err := os.MkdirAll(outdir, 0o755); err != nil {
		return "", err
	}
	root, err := yggRoot()
	if err != nil {
		return "", fmt.Errorf("materialising shaker: %w", err)
	}
	stage, err := os.MkdirTemp(outdir, ".ygg-export-")
	if err != nil {
		return "", err
	}
	defer os.RemoveAll(stage)
	out, runErr := (request{"shake", prog, stage, o.full, o.pruneInit, o.portReads, o.checked}).invoke(root, host, evalStyle)
	out = strings.ReplaceAll(out, stage, outdir)
	if sentinel, ok := shakeFailReport(out); ok {
		os.Stderr.WriteString(out)
		return "", fmt.Errorf("%s\n  %s", sentinel, shakeFailHint(sentinel))
	}
	if runErr != nil {
		os.Stderr.WriteString(out)
		return "", runErr
	}
	for _, name := range []string{"kernel.kl", "yggdrasil.manifest", "yggdrasil.manifest.txt"} {
		if fi, err := os.Lstat(filepath.Join(stage, name)); err != nil || !fi.Mode().IsRegular() || fi.Size() == 0 {
			os.Stderr.WriteString(out)
			return "", fmt.Errorf("shake produced no %s (host=%s)\n  did the program load cleanly on the host?", name, strings.Join(host, " "))
		}
	}
	report, err := os.ReadFile(filepath.Join(stage, "yggdrasil.manifest.txt"))
	if err != nil {
		return "", err
	}
	lines := strings.FieldsFunc(string(report), func(r rune) bool { return r == '\n' || r == '\r' })
	if versions := launcherCall("ygg.export-version", lines); len(versions) != 1 {
		return "", errors.New("shake manifest requires one kernel version")
	} else if o.kernel != "" && versions[0] != o.kernel {
		return "", fmt.Errorf("--kernel %s: the stage-1 host runs a different kernel; set $YGGDRASIL_HOST or --host to a host on %s", o.kernel, o.kernel)
	}
	users := launcherCall("ygg.export-users", lines)
	if len(users) == 0 {
		return "", errors.New("shake manifest has no user entries")
	}
	for _, name := range users {
		if !filepath.IsLocal(name) || filepath.Base(name) != name || name == "kernel.kl" || filepath.Ext(name) != ".kl" {
			return "", fmt.Errorf("invalid user artifact %q", name)
		}
		if info, err := os.Lstat(filepath.Join(stage, name)); err != nil || !info.Mode().IsRegular() {
			return "", fmt.Errorf("missing user artifact %q", name)
		}
	}
	if !quiet {
		os.Stderr.WriteString(out)
	}
	if err := publishExport(stage, outdir, 3+len(users), os.Rename); err != nil {
		return "", err
	}
	return outdir, nil
}

// shakeFailReport picks the shake's own FAIL sentinel out of the host
// output, the way failReport does for the typecheck gate. The shaker
// prints "yggdrasil-shake: FAIL <what> ..." and then aborts before writing
// kernel.kl, so a refused shake reads as a named analysis failure rather
// than as "the program did not load".
func shakeFailReport(out string) (string, bool) {
	i := strings.Index(out, "yggdrasil-shake: FAIL")
	if i < 0 {
		return "", false
	}
	line := out[i:]
	if j := strings.IndexByte(line, '\n'); j >= 0 {
		line = line[:j]
	}
	return strings.TrimRight(line, "\r"), true
}

// shakeFailHint explains a sentinel in one line; unknown checks get a
// generic line, so a new check in the shaker needs no Go change to be
// reported usefully.
func shakeFailHint(sentinel string) string {
	if strings.Contains(sentinel, "init-order") {
		return "a toplevel form reads a global before any earlier form sets it; reorder the program (see docs/analysis-rules.md)"
	}
	return "the shaker refused this program; no artifacts were written"
}

// check runs the build-time typecheck gate: a separate host process loads
// yggdrasil.shen and evaluates (yggdrasil.check ["prog"]), which loads the
// program's forms under (tc +) with per-form blame. Success is detected by
// a complete success record and a successful process exit. The
// separate process is deliberate: the check evaluates the user program into
// the host image, and sharing that image with a shake would let user macros
// leak into bootstrap — two processes make "check passes ⇒ shake output
// unchanged" true by construction. Returns the check host's kernel version
// for manifest recording.
func check(prog string, host []string, evalStyle string) (string, error) {
	out, ver, ok, err := runCheck(prog, host, evalStyle)
	if err != nil {
		return "", err
	}
	if !ok {
		os.Stderr.WriteString(failReport(out))
		if host == nil {
			host = defaultHost()
		}
		return "", fmt.Errorf("typecheck failed: %s (host=%s)", prog, strings.Join(host, " "))
	}
	return ver, nil
}

// failReport trims host output to the check report: everything from the
// first sentinel line onward (progress lines for forms that DID check,
// then the FAIL). Without a sentinel (host crash), the whole output is
// the report.
func failReport(out string) string {
	if i := strings.Index(out, "yggdrasil-check:"); i >= 0 {
		if j := strings.LastIndex(out[:i], "\n"); j >= 0 {
			return out[j+1:]
		}
		return out[i:]
	}
	return out
}

// runCheck drives the host and returns its combined output alongside the
// parsed sentinel, so callers (and tests) can inspect the FAIL report.
func runCheck(prog string, host []string, evalStyle string) (out, ver string, ok bool, err error) {
	if host == nil {
		host = defaultHost()
	}
	if host == nil {
		return "", "", false, errors.New(noHost("check"))
	}
	prog, _ = filepath.Abs(prog)
	if _, statErr := os.Stat(prog); statErr != nil {
		return "", "", false, fmt.Errorf("program not found: %s", prog)
	}
	root, err := yggRoot()
	if err != nil {
		return "", "", false, fmt.Errorf("materialising shaker: %w", err)
	}
	out, err = (request{Action: "check", Program: prog}).invoke(root, host, evalStyle)
	// Preserve the existing missing-launcher diagnostic from check.
	var launch *os.PathError
	if err != nil && out == "" && !errors.As(err, &launch) && !errors.Is(err, exec.ErrNotFound) {
		return "", "", false, err
	}
	ver, ok = parseCheckOK(out)
	if err != nil {
		return out, "", false, nil
	}
	return out, ver, ok, nil
}

func parseCheckOK(out string) (string, bool) {
	var records []string
	for _, line := range strings.Split(out, "\n") {
		line = strings.TrimSpace(line)
		if strings.HasPrefix(line, "yggdrasil-check:") {
			records = append(records, line)
		}
	}
	version := launcherCall("ygg.check-evidence", records)
	if len(version) != 1 {
		return "", false
	}
	return version[0], true
}

func runAt(argv []string, cwd string) (string, error) {
	cmd := exec.Command(argv[0], argv[1:]...)
	cmd.Dir = cwd
	b, err := cmd.CombinedOutput()
	return string(b), err
}

// ---- stage 2 builders ----

type capabilityError struct{ message string }

func (e capabilityError) Error() string { return e.message }

// shakeExitCode is 3 for a capability limit, which Bifrost reports as a SKIP,
// and 1 for anything else.
func shakeExitCode(err error) int {
	var unsupported capabilityError
	if errors.As(err, &unsupported) {
		return 3
	}
	return 1
}

// ---- CLI ----

func main() {
	if len(os.Args) == 3 && os.Args[1] == "--shen-worker" {
		if err := worker(os.Args[2]); err != nil {
			fmt.Fprintln(os.Stderr, err)
			os.Exit(1)
		}
		return
	}
	os.Exit(run(os.Args[1:]))
}

func run(args []string) int {
	args = cliPlan(args)
	if args[0] == "usage" {
		fmt.Fprintln(os.Stderr, "usage: yggdrasil <shake|check|why|facts|kernels> ...")
		return 2
	}
	cmd, rest := args[0], args[1:]
	switch cmd {
	case "kernels":
		return cmdKernels()
	case "shake":
		return cmdShake(rest)
	case "check":
		return cmdCheck(rest)
	case "why":
		return cmdWhy(rest)
	case "facts":
		return cmdFacts(rest)
	default:
		fmt.Fprintf(os.Stderr, "yggdrasil: unknown subcommand %q\n", rest[0])
		return 2
	}
}

func cliHost(option string) []string {
	if parts, _ := hostCommand(option); len(parts) > 0 {
		return parts
	}
	if found := defaultHost(); found != nil {
		return found
	}
	return []string{"builtin"}
}

func cmdShake(rest []string) int {
	fs := flag.NewFlagSet("yggdrasil shake", flag.ContinueOnError)
	fs.SetOutput(os.Stderr)
	hostFlag := fs.String("host", "", `stage-1 host launcher (builtin, shen-jit, shen-wasm, or shen-scheme); default: auto-detected`)
	evalStyle := fs.String("eval-style", "sub", "how the host evaluates the shake expr (sub | positional)")
	kernel := fs.String("kernel", "", "require the slice to be on this kernel (see yggdrasil kernels); the stage-1 host decides it")
	typecheck := fs.Bool("typecheck", false, "typecheck PROG under (tc +) on the host before shaking; failure aborts with no artifacts, success is recorded as typechecked= in the manifest")
	pruneFlag := fs.Bool("prune-init", false, "stage 4: drop toplevel (set V Lit) forms whose global nothing reads; recorded as pruned-init= in the manifest")
	portReadsFlag := fs.String("port-reads", "", "space- or comma-separated list of globals read natively by the downstream runtime (for --prune-init)")
	noShake := fs.Bool("no-shake", false, "emit the FULL program (every kernel defun, the eval-capable initialiser, no trimming) instead of the shaken slice; the manifest records shaken=false")
	if err := fs.Parse(rest); err != nil {
		return 2
	}
	portReads, err := parsePortReads(*portReadsFlag)
	if err != nil {
		fmt.Fprintln(os.Stderr, "yggdrasil:", err)
		return 2
	}
	opts := shakeOpts{
		kernel:    *kernel,
		full:      *noShake,
		pruneInit: *pruneFlag,
		portReads: portReads,
	}
	if fs.NArg() < 2 {
		fmt.Fprintln(os.Stderr, "usage: yggdrasil shake PROG OUTDIR")
		return 2
	}
	prog, outdir := fs.Arg(0), fs.Arg(1)
	host := cliHost(*hostFlag)

	if *typecheck {
		ver, err := check(prog, host, *evalStyle)
		if err != nil {
			fmt.Fprintln(os.Stderr, "yggdrasil:", err)
			return 1
		}
		if ver == "" {
			ver = "?"
		}
		opts.checked = []string{strings.Join(host, " "), ver}
	}

	out, err := shakeMode(prog, outdir, host, *evalStyle, false, opts)
	if err != nil {
		fmt.Fprintln(os.Stderr, "yggdrasil:", err)
		return shakeExitCode(err)
	}
	fmt.Println("shaken ->", out)
	entries, _ := os.ReadDir(out)
	for _, e := range entries {
		fmt.Println("  " + e.Name())
	}
	return 0
}

// cmdCheck is the standalone form of the typecheck gate: no outdir, no
// shake, no manifest — fast feedback for iterating on typed sources.
func cmdCheck(rest []string) int {
	fs := flag.NewFlagSet("yggdrasil check", flag.ContinueOnError)
	fs.SetOutput(os.Stderr)
	hostFlag := fs.String("host", "", `stage-1 host launcher (e.g. "node /p/shen.js"); default: shen-jit`)
	evalStyle := fs.String("eval-style", "sub", "how the host evaluates the check expr (sub | positional)")
	if err := fs.Parse(rest); err != nil {
		return 2
	}
	if fs.NArg() < 1 {
		fmt.Fprintln(os.Stderr, "usage: yggdrasil check PROG [--host ...] [--eval-style ...]")
		return 2
	}
	prog := fs.Arg(0)
	host := cliHost(*hostFlag)
	ver, err := check(prog, host, *evalStyle)
	if err != nil {
		fmt.Fprintln(os.Stderr, "yggdrasil:", err)
		return 1
	}
	if ver == "" {
		ver = "?"
	}
	fmt.Printf("typechecked %s (kernel %s)\n", prog, ver)
	return 0
}

// ---- footprint attribution (why) ----

// runWhy drives the host through (yggdrasil.why ["prog"]) - or why-trace
// when target is non-empty - and returns the report: host output from the
// first sentinel line on. Like check it runs in its own host process, and
// requires both a report and a successful process exit.
func runWhy(prog string, target string, host []string, evalStyle string) (string, error) {
	if host == nil {
		host = defaultHost()
	}
	if host == nil {
		return "", errors.New(noHost("why"))
	}
	prog, _ = filepath.Abs(prog)
	if _, statErr := os.Stat(prog); statErr != nil {
		return "", fmt.Errorf("program not found: %s", prog)
	}
	root, err := yggRoot()
	if err != nil {
		return "", fmt.Errorf("materialising shaker: %w", err)
	}
	req := request{Action: "why", Program: prog}
	if target != "" {
		req.Action = "why-trace"
		req.Destination = target
	}
	out, err := req.invoke(root, host, evalStyle)
	if err != nil {
		os.Stderr.WriteString(out)
		return "", err
	}
	report, ok := whyReport(out)
	if !ok {
		os.Stderr.WriteString(out)
		return "", fmt.Errorf("why produced no report (host=%s)\n  did the program load cleanly on the host?", strings.Join(host, " "))
	}
	return report, nil
}

// whyReport cuts host output down to the report: the sentinel line and
// every line after it, minus the host's trailing "done" echo.
func whyReport(out string) (string, bool) {
	i := strings.Index(out, "yggdrasil-why:")
	if i < 0 {
		return "", false
	}
	lines := strings.Split(strings.TrimRight(out[i:], "\n"), "\n")
	if n := len(lines); n > 0 && strings.TrimSpace(lines[n-1]) == "done" {
		lines = lines[:n-1]
	}
	return strings.Join(lines, "\n") + "\n", true
}

func cmdWhy(rest []string) int {
	fs := flag.NewFlagSet("yggdrasil why", flag.ContinueOnError)
	fs.SetOutput(os.Stderr)
	hostFlag := fs.String("host", "", `stage-1 host launcher (e.g. "node /p/shen.js"); default: shen-jit`)
	evalStyle := fs.String("eval-style", "sub", "how the host evaluates the why expr (sub | positional)")
	trace := fs.String("trace", "", "also print the shortest call chain from the program to this kernel function")
	if err := fs.Parse(rest); err != nil {
		return 2
	}
	if fs.NArg() < 1 {
		fmt.Fprintln(os.Stderr, "usage: yggdrasil why PROG [--trace FN] [--host ...] [--eval-style ...]")
		return 2
	}
	prog := fs.Arg(0)
	host := cliHost(*hostFlag)
	report, err := runWhy(prog, *trace, host, *evalStyle)
	if err != nil {
		fmt.Fprintln(os.Stderr, "yggdrasil:", err)
		return 1
	}
	os.Stdout.WriteString(report)
	return 0
}

// ---- facts: the Datalog oracle's input ----
//
// `yggdrasil facts PROG OUTDIR` runs (yggdrasil.facts ...) on the host,
// which writes one TSV file per relation in analysis/analysis.dl. Nothing
// about the shake changes: the fact dump is a sibling entry point that
// reuses the same pipeline and writes no artifact. The relations are the
// input to Souffle (`souffle -F OUTDIR -D out analysis/analysis.dl`) in CI
// and to analysis/refeval.py locally; both must compute a `reach` set equal
// to kernel.kl's defun list minus the synthesised shen.initialise. See
// docs/analysis-rules.md.
//
// Same trust model as shake and why: success is the sentinel line plus the
// fact files existing on disk and a successful host exit.
func facts(prog, outdir string, host []string, evalStyle string, quiet bool, opts ...shakeOpts) (string, error) {
	o, oerr := only(opts)
	if oerr != nil {
		return "", oerr
	}
	if host == nil {
		host = defaultHost()
	}
	if host == nil {
		return "", errors.New(noHost("facts"))
	}
	prog, _ = filepath.Abs(prog)
	outdir, _ = filepath.Abs(outdir)
	if _, err := os.Stat(prog); err != nil {
		return "", fmt.Errorf("program not found: %s", prog)
	}
	if err := os.MkdirAll(outdir, 0o755); err != nil {
		return "", err
	}
	root, err := yggRoot()
	if err != nil {
		return "", fmt.Errorf("materialising shaker: %w", err)
	}
	stage, err := os.MkdirTemp(outdir, ".ygg-export-")
	if err != nil {
		return "", err
	}
	defer os.RemoveAll(stage)
	out, err := (request{"facts", prog, stage, false, o.pruneInit, o.portReads, o.checked}).invoke(root, host, evalStyle)
	out = strings.ReplaceAll(out, stage, outdir)
	if err != nil {
		os.Stderr.WriteString(out)
		return "", err
	}
	if !strings.Contains(out, "yggdrasil-facts:") {
		os.Stderr.WriteString(out)
		return "", fmt.Errorf("facts produced no dump (host=%s)\n  did the program load cleanly on the host?", strings.Join(host, " "))
	}
	// Every relation analysis.dl declares .input for must exist, even when
	// empty: Souffle errors on a missing fact file, and a silently absent
	// relation would quietly shrink reach.
	relations := launcherCall("ygg.fact-relations", nil)
	for _, rel := range relations {
		if fi, err := os.Lstat(filepath.Join(stage, rel+".facts")); err != nil || !fi.Mode().IsRegular() {
			os.Stderr.WriteString(out)
			return "", fmt.Errorf("facts dump is missing %s.facts", rel)
		}
	}
	if !quiet {
		os.Stderr.WriteString(out)
	}
	if err := publishExport(stage, outdir, len(relations), os.Rename); err != nil {
		return "", err
	}
	return outdir, nil
}

// Publish only files created by this request. Leave an existing output
// intact on a failed host invocation, including when it exits zero.
func publishExport(stage, dest string, expected int, move func(string, string) error) error {
	entries, err := os.ReadDir(stage)
	if err != nil {
		return err
	}
	if len(entries) != expected {
		return errors.New("unexpected export inventory")
	}
	existing := map[string]bool{}
	for _, e := range entries {
		if !e.Type().IsRegular() {
			return fmt.Errorf("unexpected export entry %s", e.Name())
		}
		info, err := os.Lstat(filepath.Join(dest, e.Name()))
		if errors.Is(err, os.ErrNotExist) {
			continue
		}
		if err != nil {
			return err
		}
		if !info.Mode().IsRegular() {
			return fmt.Errorf("unsafe export destination %s", e.Name())
		}
		existing[e.Name()] = true
	}
	// A previous report is user-controlled. Never use it to delete files.
	if existing["yggdrasil.manifest.txt"] {
		report, err := os.ReadFile(filepath.Join(dest, "yggdrasil.manifest.txt"))
		if err != nil {
			return err
		}
		lines := strings.FieldsFunc(string(report), func(r rune) bool { return r == '\n' || r == '\r' })
		for _, old := range launcherCall("ygg.export-users", lines) {
			if !existing[old] && filepath.IsLocal(old) && filepath.Base(old) == old {
				if _, err := os.Lstat(filepath.Join(dest, old)); !errors.Is(err, os.ErrNotExist) {
					return fmt.Errorf("previous export contains %q, use a fresh directory", old)
				}
			}
		}
	}
	backup, err := os.MkdirTemp(dest, ".ygg-backup-")
	if err != nil {
		return err
	}
	var saved, placed []string
	rollback := func(cause error) error {
		failures := []error{cause}
		for _, name := range placed {
			failures = append(failures, os.Remove(filepath.Join(dest, name)))
		}
		for _, name := range saved {
			failures = append(failures, os.Rename(filepath.Join(backup, name), filepath.Join(dest, name)))
		}
		return errors.Join(append(failures, os.Remove(backup))...)
	}
	for _, e := range entries {
		name := e.Name()
		target := filepath.Join(dest, name)
		if existing[name] {
			if err := os.Rename(target, filepath.Join(backup, name)); err != nil {
				return rollback(err)
			}
			saved = append(saved, name)
		}
		if err := move(filepath.Join(stage, name), target); err != nil {
			return rollback(err)
		}
		placed = append(placed, name)
	}
	return os.RemoveAll(backup)
}

func cmdFacts(rest []string) int {
	fs := flag.NewFlagSet("yggdrasil facts", flag.ContinueOnError)
	fs.SetOutput(os.Stderr)
	hostFlag := fs.String("host", "", `stage-1 host launcher (builtin, shen-jit, shen-wasm, or shen-scheme); default: auto-detected`)
	evalStyle := fs.String("eval-style", "sub", "how the host evaluates the facts expr (sub | positional)")
	portReadsFlag := fs.String("port-reads", "", "space- or comma-separated list of globals read natively by the downstream runtime")
	if err := fs.Parse(rest); err != nil {
		return 2
	}
	portReads, err := parsePortReads(*portReadsFlag)
	if err != nil {
		fmt.Fprintln(os.Stderr, "yggdrasil:", err)
		return 2
	}
	opts := shakeOpts{portReads: portReads}
	if fs.NArg() < 2 {
		fmt.Fprintln(os.Stderr, "usage: yggdrasil facts PROG OUTDIR [--host ...] [--eval-style ...] [--port-reads ...]")
		return 2
	}
	prog, outdir := fs.Arg(0), fs.Arg(1)
	host := cliHost(*hostFlag)
	if _, err := facts(prog, outdir, host, *evalStyle, false, opts); err != nil {
		fmt.Fprintln(os.Stderr, "yggdrasil:", err)
		return 1
	}
	return 0
}
