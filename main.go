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
//	source   PROG OUT.shen  inline leading literal loads in dependency order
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
//go:generate sh scripts/compose.sh
//go:embed yggdrasil.shen versions.json compose/generated/yggdrasil.shen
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
	if f, err := os.Stat(path); err == nil && f.Mode().IsRegular() {
		return path
	}
	if windows {
		for _, ext := range exts {
			if f, err := os.Stat(path + ext); err == nil && f.Mode().IsRegular() {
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

// Resolve before moving into the kernel cache. An existing path, including
// spaces, takes precedence over the legacy "command args" form.
func hostArgs(raw string) []string {
	if raw == "" {
		return nil
	}
	if hit := findExecutablePath(raw); hit != "" {
		abs, _ := filepath.Abs(hit)
		if filepath.Base(abs) == "shen-wasm-cli.mjs" {
			tsx := filepath.Join(filepath.Dir(abs), "..", "node_modules", ".bin", "tsx")
			if hit := findExecutablePath(tsx); hit != "" {
				return []string{hit, abs}
			}
			if hit, err := exec.LookPath("tsx"); err == nil {
				return []string{hit, abs}
			}
		}
		return []string{abs}
	}
	args := strings.Fields(raw)
	if len(args) == 0 {
		return []string{raw}
	}
	for i, arg := range args {
		if hit := findExecutablePath(arg); hit != "" && (i == 0 || strings.HasSuffix(arg, ".mjs")) {
			args[i], _ = filepath.Abs(hit)
		}
	}
	return args
}

func defaultHost() []string {
	for _, env := range []string{"YGGDRASIL_HOST", "BIFROST_SHEN_JIT", "BIFROST_SHEN_SCHEME", "BIFROST_SHEN_WASM"} {
		if v := os.Getenv(env); v != "" {
			return hostArgs(v)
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
			return hostArgs(wasmCLI)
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
	full      bool     // --no-shake: emit the full program, not the slice
	pruneInit bool     // --prune-init: stage-4 dead-initialisation pruning
	portReads []string // --port-reads: globals a downstream runtime reads natively
}

func shakeExpr(prog, outdir string, o shakeOpts) (string, error) {
	fn := "yggdrasil.shake"
	if o.full {
		fn = "yggdrasil.shake-full"
	}
	return fmt.Sprintf(`(%s [%s] %s)`, fn, shenString(prog), shenString(outdir)), nil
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
	// shakeExpr (trace.go) chooses the Shen entry point from the two modes
	// that pick one -- yggdrasil.shake, .shake-full (--no-shake) or
	// .shake-traced (--trace) -- and wrapShakeExpr (prune.go) then wraps
	// whichever it chose with --prune-init's globals. The default path is
	// byte-for-byte the expression this function has always sent.
	expr, err := shakeExpr(prog, outdir, o)
	if err != nil {
		return "", err
	}
	expr, err = wrapShakeExpr(expr, o)
	if err != nil {
		return "", err
	}

	// Require evidence of this invocation, even when OUTDIR already exists.
	expr = "(do " + expr + " (output \"yggdrasil-export: OK~%\") done)"
	out, hostErr := invokeHost(host, root, evalStyle, "shake", expr)
	if sentinel, ok := shakeFailReport(out); ok {
		os.Stderr.WriteString(out)
		return "", fmt.Errorf("%s\n  %s", sentinel, shakeFailHint(sentinel))
	}
	if hostErr != nil {
		return "", hostErr
	}
	kernel := filepath.Join(outdir, "kernel.kl")
	if fi, err := os.Stat(kernel); err != nil || !fi.Mode().IsRegular() || fi.Size() == 0 || !strings.Contains(out, "yggdrasil-export: OK") {
		os.Stderr.WriteString(out)
		return "", fmt.Errorf("shake produced no kernel.kl (host=%s)\n  did the program load cleanly on the host?", strings.Join(host, " "))
	}
	if !quiet {
		os.Stderr.WriteString(strings.Replace(out, "yggdrasil-export: OK\n", "", 1))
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
// the sentinel line, never the exit code (same trust model as shake). The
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
	expr := fmt.Sprintf(`(yggdrasil.check [%s])`, shenString(prog))

	out, err = invokeHost(host, root, evalStyle, "check", expr)
	if err != nil {
		return out, "", false, fmt.Errorf("typecheck failed: %w", err)
	}
	ver, ok = parseCheckOK(out)
	return out, ver, ok, nil
}

// parseCheckOK scans combined host output for the check sentinel and pulls
// the kernel version out of it. ok is false when no OK sentinel is present
// (a FAIL sentinel, a host crash, or garbage all land here).
func parseCheckOK(out string) (version string, ok bool) {
	for line := range strings.SplitSeq(out, "\n") {
		line = strings.TrimSpace(line)
		if !strings.HasPrefix(line, "yggdrasil-check:") {
			continue
		}
		count, found := strings.CutPrefix(line, "yggdrasil-check: OK files=1 inferences=")
		n, v, sep := strings.Cut(count, " version=")
		if ok || !found || !sep || v == "" || n == "" || (n != "?" && strings.Trim(n, "0123456789") != "") {
			return "", false
		}
		version, ok = v, true
	}
	return version, ok
}

// appendTypecheckManifest records a passing check in both manifest files.
// Appended from Go rather than threaded into write-manifest because the
// shake host cannot know the check happened (separate process); builders
// must ignore keys they do not recognise, so appending is contract-safe.
// The recorded kernel version is the CHECK host's, which may differ from
// the vendored slice's kernel-version= line — recording both is honest.
func appendTypecheckManifest(outdir string, host []string, kernelVer string) error {
	if host == nil {
		host = defaultHost()
	}
	hostStr := strings.Join(host, " ")
	if kernelVer == "" {
		kernelVer = "?"
	}
	txt := fmt.Sprintf("typechecked=true\ntypecheck-host=%s\ntypecheck-kernel=%s\n", hostStr, kernelVer)
	if err := appendFile(filepath.Join(outdir, "yggdrasil.manifest.txt"), txt); err != nil {
		return err
	}
	sexp := fmt.Sprintf("(\"typechecked\" true)\n(\"typecheck-host\" %q)\n(\"typecheck-kernel\" %q)\n", hostStr, kernelVer)
	return appendFile(filepath.Join(outdir, "yggdrasil.manifest"), sexp)
}

func appendFile(path, s string) error {
	f, err := os.OpenFile(path, os.O_APPEND|os.O_WRONLY, 0o644)
	if err != nil {
		return err
	}
	defer f.Close()
	_, err = f.WriteString(s)
	return err
}

// All commands use the same host argument and error handling.
func invokeHost(host []string, root, style, action, expr string) (string, error) {
	argv := append([]string{}, host...)
	switch style {
	case "positional":
		driver, done, err := driverFile("_"+action+"_driver.shen", expr)
		if err != nil {
			return "", err
		}
		defer done()
		argv = append(argv, driver)
	case "sub":
		argv = append(argv, "eval", "-q", "-l", "yggdrasil.shen", "-e", expr)
	default:
		return "", fmt.Errorf("unknown eval style %q", style)
	}
	out, err := runAt(wrapExecutable(argv), root)
	if err != nil {
		return out, fmt.Errorf("%s: %w\n%s", host[0], err, out)
	}
	return out, nil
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

// manifestUserFiles reads the user= lines of the txt manifest, in order.
func manifestUserFiles(outdir string) ([]string, error) {
	b, err := os.ReadFile(filepath.Join(outdir, "yggdrasil.manifest.txt"))
	if err != nil {
		return nil, err
	}
	var out []string
	for _, line := range strings.Split(string(b), "\n") {
		if v, ok := strings.CutPrefix(strings.TrimRight(line, "\r"), "user="); ok && v != "" {
			out = append(out, v)
		}
	}
	if len(out) == 0 {
		return nil, fmt.Errorf("no user= line in %s/yggdrasil.manifest.txt", outdir)
	}
	return out, nil
}

// manifestPairs reads the shake manifest as a set of "key=value" lines.  Only
// membership is needed (does the manifest say needs-eval=true?), and repeated
// keys like fn= are common, so a set of whole lines is the honest shape --
// a map[key]value would silently drop all but the last fn=.
func manifestPairs(outdir string) map[string]bool {
	b, err := os.ReadFile(filepath.Join(outdir, "yggdrasil.manifest.txt"))
	if err != nil {
		return nil // no manifest: callers treat this as "cannot tell"
	}
	pairs := map[string]bool{}
	for _, ln := range strings.Split(string(b), "\n") {
		if ln = strings.TrimSpace(ln); ln != "" {
			pairs[ln] = true
		}
	}
	return pairs
}

// ---- CLI ----

func main() { os.Exit(run(os.Args[1:])) }

func run(args []string) int {
	if len(args) == 0 {
		fmt.Fprintln(os.Stderr, "usage: yggdrasil <source|shake|check|why|facts|kernels> ...")
		return 2
	}
	cmd, rest := args[0], args[1:]
	switch cmd {
	case "kernels":
		return cmdKernels()
	case "source":
		return cmdSource(rest)
	case "shake":
		return cmdShake(rest)
	case "check":
		return cmdCheck(rest)
	case "why":
		return cmdWhy(rest)
	case "facts":
		return cmdFacts(rest)
	default:
		fmt.Fprintf(os.Stderr, "yggdrasil: unknown subcommand %q\n", cmd)
		return 2
	}
}

func cmdShake(rest []string) int {
	fs := flag.NewFlagSet("yggdrasil shake", flag.ContinueOnError)
	fs.SetOutput(os.Stderr)
	hostFlag := fs.String("host", "", `stage-1 host launcher (shen-jit, shen-wasm, or shen-scheme); default: auto-detected`)
	evalStyle := fs.String("eval-style", "sub", "how the host evaluates the shake expr (sub | positional)")
	kernel := fs.String("kernel", "", "require the slice to be on this kernel (see yggdrasil kernels); the stage-1 host decides it")
	typecheck := fs.Bool("typecheck", false, "typecheck PROG under (tc +) on the host before shaking; failure aborts with no artifacts, success is recorded as typechecked= in the manifest")
	pruneFlag := fs.Bool("prune-init", false, "stage 4: drop toplevel (set V Lit) forms whose global nothing reads; recorded as pruned-init= in the manifest")
	portReadsFlag := fs.String("port-reads", "", "space- or comma-separated list of globals read natively by the downstream runtime (for --prune-init)")
	noShake := fs.Bool("no-shake", false, "emit the FULL program (every kernel defun, the eval-capable initialiser, no trimming) instead of the shaken slice; the manifest records shaken=false")
	if err := fs.Parse(reorderArgs(rest, "host", "eval-style", "kernel", "port-reads")); err != nil {
		return 2
	}
	var portReads []string
	if *portReadsFlag != "" {
		portReads = strings.Fields(strings.ReplaceAll(*portReadsFlag, ",", " "))
	}
	opts := shakeOpts{
		full:      *noShake,
		pruneInit: *pruneFlag,
		portReads: portReads,
	}
	if fs.NArg() < 2 {
		fmt.Fprintln(os.Stderr, "usage: yggdrasil shake PROG OUTDIR")
		return 2
	}
	prog, outdir := fs.Arg(0), fs.Arg(1)
	host := hostArgs(*hostFlag)
	var checkedKernel string
	if *typecheck {
		ver, err := check(prog, host, *evalStyle)
		if err != nil {
			fmt.Fprintln(os.Stderr, "yggdrasil:", err)
			return 1
		}
		checkedKernel = ver
	}

	out, err := shakeMode(prog, outdir, host, *evalStyle, false, opts)
	if err != nil {
		fmt.Fprintln(os.Stderr, "yggdrasil:", err)
		return shakeExitCode(err)
	}
	if err := requireKernel(out, *kernel); err != nil {
		fmt.Fprintln(os.Stderr, "yggdrasil:", err)
		return 1
	}
	if *typecheck {
		if err := appendTypecheckManifest(out, host, checkedKernel); err != nil {
			fmt.Fprintln(os.Stderr, "yggdrasil: recording typecheck in manifest:", err)
			return 1
		}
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
	if err := fs.Parse(reorderArgs(rest, "host", "eval-style")); err != nil {
		return 2
	}
	if fs.NArg() < 1 {
		fmt.Fprintln(os.Stderr, "usage: yggdrasil check PROG [--host ...] [--eval-style ...]")
		return 2
	}
	prog := fs.Arg(0)
	host := hostArgs(*hostFlag)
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
// like check the sentinel, not the exit code, decides whether it worked.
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
	expr := fmt.Sprintf(`(yggdrasil.why [%s])`, shenString(prog))
	if target != "" {
		expr = fmt.Sprintf(`(yggdrasil.why-trace [%s] %s)`, shenString(prog), target)
	}

	out, hostErr := invokeHost(host, root, evalStyle, "why", expr)
	if hostErr != nil {
		return "", hostErr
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
	if err := fs.Parse(reorderArgs(rest, "host", "eval-style", "trace")); err != nil {
		return 2
	}
	if fs.NArg() < 1 {
		fmt.Fprintln(os.Stderr, "usage: yggdrasil why PROG [--trace FN] [--host ...] [--eval-style ...]")
		return 2
	}
	prog := fs.Arg(0)
	host := hostArgs(*hostFlag)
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
// fact files existing on disk, never the host's exit code.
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
	expr := fmt.Sprintf(`(yggdrasil.facts [%s] %s)`, shenString(prog), shenString(outdir))
	expr, err = wrapShakeExpr(expr, o)
	if err != nil {
		return "", err
	}

	out, hostErr := invokeHost(host, root, evalStyle, "facts", expr)
	if hostErr != nil {
		return "", hostErr
	}
	if !strings.Contains(out, "yggdrasil-facts:") {
		os.Stderr.WriteString(out)
		return "", fmt.Errorf("facts produced no dump (host=%s)\n  did the program load cleanly on the host?", strings.Join(host, " "))
	}
	// Every relation analysis.dl declares .input for must exist, even when
	// empty: Souffle errors on a missing fact file, and a silently absent
	// relation would quietly shrink reach.
	for _, rel := range factRelations {
		if _, err := os.Stat(filepath.Join(outdir, rel+".facts")); err != nil {
			os.Stderr.WriteString(out)
			return "", fmt.Errorf("facts dump is missing %s.facts", rel)
		}
	}
	if !quiet {
		os.Stderr.WriteString(out)
	}
	return outdir, nil
}

// factRelations is the .input set of analysis/analysis.dl, in declaration
// order. Keep the two in step.
var factRelations = []string{
	"kernel", "callpos", "argpos", "datasym", "mentionsprim",
	"top", "formmentions", "formmentionsef",
	"rawsym", "usersym", "entry", "prim", "cap", "portGlobal", "initprim",
	"userintern", "userglobal",
	"readsIn", "reads", "writes", "portReads",
	"defwrite", "fcall", "formcalls", "formwrite", "succ",
	"defunwrite", "called", "readglobal",
	"readentry", "datadecl", "datacut", "datacutprim", "formmentionsrd",
}

func cmdFacts(rest []string) int {
	fs := flag.NewFlagSet("yggdrasil facts", flag.ContinueOnError)
	fs.SetOutput(os.Stderr)
	hostFlag := fs.String("host", "", `stage-1 host launcher (shen-jit, shen-wasm, or shen-scheme); default: auto-detected`)
	evalStyle := fs.String("eval-style", "sub", "how the host evaluates the facts expr (sub | positional)")
	portReadsFlag := fs.String("port-reads", "", "space- or comma-separated list of globals read natively by the downstream runtime")
	if err := fs.Parse(reorderArgs(rest, "host", "eval-style", "port-reads")); err != nil {
		return 2
	}
	var portReads []string
	if *portReadsFlag != "" {
		portReads = strings.Fields(strings.ReplaceAll(*portReadsFlag, ",", " "))
	}
	opts := shakeOpts{portReads: portReads}
	if fs.NArg() < 2 {
		fmt.Fprintln(os.Stderr, "usage: yggdrasil facts PROG OUTDIR [--host ...] [--eval-style ...] [--port-reads ...]")
		return 2
	}
	prog, outdir := fs.Arg(0), fs.Arg(1)
	host := hostArgs(*hostFlag)
	if _, err := facts(prog, outdir, host, *evalStyle, false, opts); err != nil {
		fmt.Fprintln(os.Stderr, "yggdrasil:", err)
		return 1
	}
	return 0
}

// reorderArgs moves flags (and the values of named value-flags) ahead of
// positionals so flags may appear after PROG/OUTDIR. Mirrors bifrost's helper.
func reorderArgs(args []string, valueFlags ...string) []string {
	vf := map[string]bool{}
	for _, f := range valueFlags {
		vf[f] = true
	}
	var flags, pos []string
	for i := 0; i < len(args); i++ {
		a := args[i]
		if a == "--" {
			pos = append(pos, args[i+1:]...)
			break
		}
		if strings.HasPrefix(a, "-") && a != "-" {
			flags = append(flags, a)
			name := strings.TrimLeft(a, "-")
			if eq := strings.IndexByte(name, '='); eq >= 0 {
				name = name[:eq]
			} else if vf[name] && i+1 < len(args) {
				i++
				flags = append(flags, args[i])
			}
		} else {
			pos = append(pos, a)
		}
	}
	return append(flags, pos...)
}
