# Targets and hosts

Stage 1 shakes a Shen program into a KLambda slice. Stage 2 hands that slice to
a per-target builder, which compiles it with the target port's own KL compiler.
This page covers the builder contract, the targets, and the Shen hosts stage 1
itself can run on.

## The stage-2 builder contract

A builder is given a shake output directory (`kernel.kl`, one `.kl` per user
file, and the two manifests) and must:

1. Load every defun in `kernel.kl`.
2. Call `(shen.initialise)`.
3. Run each user file's forms in manifest (`user=`) order.

Step 3 is not just defun loading. A user file carries defuns *and* toplevel
expressions, and both must execute in source order.

The vendored kernel is ShenOSKernel 42.2, whose `init.kl` defines
`shen.initialise`. The `shen.initialise` in `kernel.kl` is nevertheless the
shake's own: the shake unfolds init.kl's initialiser into its individual init
forms, keeps the ones the slice needs (see [`docs/shake.md`](shake.md)), and
writes them back as one `(defun shen.initialise () ...)`. A builder calls it
exactly as it would call the kernel's.

Builders must ignore manifest keys they do not recognise. New keys are added to
the manifest as the shaker gains checks, and a builder that fails on an unknown
key breaks on an upgrade that did not concern it.

Build and run recipes are data in [`builders.json`](../builders.json), read by
the CLI and by Bifrost's shake-then-run mode. `yggdrasil targets` prints each
target with the port it runs on and the tools it needs on PATH.

## The targets

Paths below are relative to the sibling port checkout unless they start with
`builders/`, which is this repository.

| target | builder | artifact | approximate size and startup |
|---|---|---|---|
| `c` | `builders/c/build.sh <dir> <outdir>` (`SHEN_C`) | Shen-C v0.5.0 `rc-build`: native `app.c` + Makefile and independent RC runtime | Remeasure for RC; earlier Boehm figures do not apply |
| `erlang` | `builders/erlang/build.sh <dir> <outdir>` (`SHEN_ERL`) | slice compiled to BEAM plus the small shen-erl runtime and a `run` launcher; needs Erlang/OTP at run time but never boots the full kernel | ~170 KB plus Erlang/OTP; ~1.3 s (VM boot) |
| `go` | `shen-go/cmd/yggdrasil-build <dir> <outdir>`, then `go build` | static binary | ~5.8 MB, ~11 ms; cross-compiles to linux and windows |
| `joy` | `builders/joy/build.sh <dir> <out.sji> [shen-joy]` | deterministic shen-joy image v1, run by the bounded allocation-free device VM | 308 bytes for `tests/joy-sum.shen` |
| `js` | `node ShenScript/bin/yggdrasil-build.js <dir> <out.js>` | self-contained ES module on Node 20+, Bun or Deno 2 | ~73 KB; ~0.1 s on Node |
| `julia` | `julia --project=shen-julia shen-julia/bin/yggdrasil-build.jl <dir> <outdir> --sysimage` | artifact project; with `--sysimage` a per-program sysimage, otherwise a lib-mode `.jl`. Kernel and user defuns are baked as module methods, the same AOT technique as shen-julia's own fast boot | sysimage ~266 MB, ~0.15 s warm (S42-era figure, not re-measured); lib mode ~0.5 s |
| `jit` | `builders/jit/build.sh <dir> <exe>` (`SHEN_JIT`) | one native executable: Shen/JIT's runtime with an image of the slice and the part of the port it reaches, lowered by Shen/JIT's own lowerer. An eval-capable slice carries the lowerer. See [shen-jit.md](shen-jit.md) | 0.35 MB, ~4 ms; 0.9 MB with the lowerer (macOS arm64) |
| `kl` | `go build ./cmd/kl` in the shen-go checkout, then `yggdrasil program-file` concatenates `kernel.kl`, `(shen.initialise)` and the user files into one KL stream | the slice run directly on shen-go's bare KLambda VM, no stage-2 compiler in between | |
| `lisp` | `builders/lisp/build.sh <dir> <exe>` (`LISP_IMPL=sbcl\|clisp\|ecl`, `SHEN_CL`) | saved image, or a linked executable under ECL | SBCL 2.6.8 ~121 MB, ~25 ms, or ~11.5 MB and ~0.22 s with `YGGDRASIL_SBCL_COMPRESSION=1`; CLISP ~7.8 MB, ECL ~620 KB plus libecl (S42-era figures, not re-measured) |
| `lua` | `luajit shen-lua/bin/yggdrasil-build.lua <dir> <out.lua>` | self-contained `.lua` | ~350 KB, ~20 ms |
| `rust` | `cargo run --release -p yggdrasil-build -- <dir> <outdir>` in shen-rust v0.2.0, then `cargo build --release` | static binary. Eval-free shakes link with no default features. The same scaffold builds `wasm32-wasip1` | ~0.9 MB, ~2.7 ms native. Wasm after `wasm-opt -Oz` ~266 KB (~81 KB brotli), ~8.1 ms in Node |
| `scheme` | `builders/scheme/build.sh <dir> <outdir>` (`SHEN_SCHEME`) | Scheme program dir plus a `run` launcher (`chez --script`), compiled with shen-scheme's own `kl->scheme`; overridden kernel functions (`pr`, `shen.char-stoutput?`, dict ops) come from its `overrides.scm`, exactly as its own build does. The artifact carries no KL-to-Scheme compiler, so a `needs-eval=true` slice is refused as a capability SKIP (exit 3) | ~100 KB plus Chez; ~0.4 s (compiles at load) |
| `swift` | `builders/swift/build.sh <dir> <outdir>` (`SHEN_SWIFT`) | the slice plus a `run` launcher driving the shen-swift tree-walking interpreter in `--shaken` mode | |
| `truffle` | `mvn -DskipTests package` in shen-truffle, then `java -jar target/yggdrasil-builder.jar --format jvm --runtime target/shen-truffle.jar <dir> <out>` | relocatable JVM application at `app-truffle/bin/shen-truffle` | |
| `truffle-native` | the same builder with `--format native` | platform-native executable `app-truffle-native` | |

Sizes and times are for `tests/fib.shen` on the 42.2 kernel, measured on a
4-core x86-64 Linux container (best of five runs, process start to exit,
stdout discarded). Not re-measured on 42.2: `swift`, `truffle` and
`truffle-native` (their ports were not ready on 42.2), the julia sysimage
(PackageCompiler was not installed), CLISP and ECL.

Three targets are references rather than compilations. shen-swift, shen-lua and
shen-julia artifacts reference their port's runtime rather than embedding a
generated program; shen-swift in particular is an interpreter, so there is
nothing to code-generate and the win is boot speed, a roughly 200-line shaken
kernel against the full 2,500-line one.

### Toolchains each target needs on PATH

| target | needs |
|---|---|
| `c` | `cc` (C17), `python3`, `make` |
| `erlang` | `erl`, `erlc`, `make`, `cc`, `curl`, `unzip`, `tar`, `shasum` |
| `go`, `kl` | `go` |
| `jit` | `cc`, `make`, only to build an unbuilt `../shen-jit` |
| `joy` | `python3` |
| `js` | `node` |
| `julia` | `julia` |
| `lisp` | `sbcl` |
| `lua` | `luajit` |
| `rust` | `cargo` |
| `scheme` | `chez` |
| `swift` | `swift` |
| `truffle` | `java`, `mvn` |
| `truffle-native` | `java`, `mvn`, `native-image` |

A target whose tools are absent is skipped rather than failed.

### The `rust` target, shen-rust v0.2.0

The checkout is the commit in [`.github/shen-rust.ref`](../.github/shen-rust.ref)
(`23265ee7825197b091055cd3fbdedcb79c207bc8`, tag `v0.2.0`), via
`YGGDRASIL_SHEN_RUST_DIR` or `../shen-rust`. The recipe runs
`cargo run --release -p yggdrasil-build` there. The generated crate
path-depends on that checkout. Feature flags stay the builder's:
`cannot-reach=eval` or `needs-eval=false` emits `default-features = false`
(no Cedar, no precompiled kernel, no KL interpreter); `needs-eval=true`
adds `interpreter` only. The recipe does not pass `--full`.

`boot_aot_slice` registers `value/or`, `<-address/or` and `<-vector/or`
before kernel top-level forms and `shen.initialise`. The generated `main`
calls `boot_aot_slice` and does not install those overrides itself.
`(port)` and `(release)` follow the crate version and report `0.2.0`.

On wasm32 the generated entry calls `run` directly. The 1 GB stack thread
is `#[cfg(not(target_arch = "wasm32"))]`. `*home-directory*` is `"/"` when
the host has no process cwd.

`tests/fib.shen` (81 kernel functions), measured 2026-11-11 on x86-64
Linux, rustc 1.99.1, best of five. The 0.1.1 column is the same fixture
and machine from 2026-11-10. Both are 43.4 releases; 0.2.0 has not been
measured:

| artifact | v0.1.2 | v0.1.1 |
|---|---:|---:|
| native `cargo build --release` | 923,312 bytes, 2.68 ms | 1,216,016 bytes, 1.93 ms |
| `wasm32-wasip1` raw | 430,156 bytes | 717,308 bytes |
| after `wasm-opt -Oz` | 265,721 bytes, 8.10 ms Node | 477,605 bytes, 10.46 ms Node |
| brotli `-q 11` | 80,772 bytes | 94,905 bytes |

shen-rust's own published profile is a smaller, older fib slice (54 kernel
defuns): 436,471 bytes after `wasm-opt`, 91,047 brotli, 10.53 ms. The
numbers above are this repository's fixture.

`.github/workflows/shen-rust.yml` builds that native binary and the wasm
module. `parity-gate.yml` still omits `rust`, because linking the
eval-capable `metaeval` slice is a much larger compile than this fib.

### The `js` target and eval

ShenScript's default mode is fully self-contained but refuses an eval-capable
slice, because the artifact would need the compiler inside it. The builder
selects its step on the manifest: `--linked` when `needs-eval=true`, plain
otherwise. `--linked` carries the compiler but imports `lib/` from the
ShenScript checkout, so a linked artifact is not portable off the build machine.

`yggdrasil build ... --target js --web` emits a browser-safe ES module instead
of the Node artifact: no `node:fs`, no streams, no `process`. Import it as
`import $ from './app.js'; $.caller('fn')(...)`. `--web` and `--linked` are
mutually exclusive, so an eval-capable program cannot be built for the browser.

### The `kl` target's output shape

The bare VM reads its program from stdin and prints a numbered prompt, echoing
each toplevel form's value, so the program's output is embedded in a REPL
transcript rather than being the whole of stdout. Goldens are checked against a
`kl` run by containment, and a transcript carrying one of the VM's declared
error markers (`Panic:`, `Recovered in Eval`, `goroutine `) fails even when the
golden is contained in it. Anything on the caller's stdin arrives *after* the
program text, as further toplevel forms, so `kl` is refused by name for a
fixture that supplies stdin.

## The bounded joy target

The `joy` target deliberately does not load the shaken Shen kernel. Its host
lowerer (`builders/joy/lower.py`) reads only the manifest-listed user KLambda,
emits normalised input, and invokes `shen-joy compile --profile core`; the
resulting `.sji` is the deployment artifact.

Accepted: first-order fixnum and boolean code with `cond`, `if`, `let`, `do`,
direct calls and tail calls, the operators `+ - * = < >` and `not`, the list
primitives `cons`, `hd`, `tl` and `cons?`, and exactly one top-level
`(output "~A~%" VALUE)`.

Rejected: `eval` and `eval-kl`, closures (`lambda`, `freeze`), exceptions
(`trap-error`), streams (`open`, `close`, `read-byte`, `write-byte`), mutable
globals (`set`, `value`), `intern`, `absvector`, any `shen.`-prefixed call,
string literals as values, arbitrary formatting, and non-tail recursion.

`and`/`or` (which the pattern compiler emits for multi-column patterns) lower
to `if`. `thaw` is rejected along with `freeze`, which covers the
`(let GoTo (freeze E) ... (thaw GoTo))` continuations the 42.x factoriser
emits under `(factorise +)`: they are closures, and the lowerer refuses them
rather than approximating them.

A rejection exits with status **3**. The CLI reads that one status as a
capability limit rather than a build failure, so parity reports a SKIP instead
of a false failure or a silently approximated semantics. Rejections come from
two places, and both exit 3: the lowerer, and `shen-joy compile` itself when
it refuses the program for a reason that is the program's (an unsupported
construct, such as non-tail recursion, an unknown name, a resource limit, or a
construct needing a profile larger than `core`). Anything else the compiler
reports, and any I/O error, is a build failure (exit 1).

`tests/joy-sum.shen` is the joy fixture; it builds and prints `32004000`.
`tests/fib.shen` is a capability SKIP on this target by design, on every
kernel version: `fib` recurses in non-tail position, which the bounded
return-stack proof rejects, and its `(output "fib 20 = ~A~%" ...)` is not the
single-`~A` output form.

```bash
yggdrasil run tests/joy-sum.shen out/ --target joy
```

The builder finds the compiler at `$SHEN_JOY_BIN`, then `shen-joy` on PATH, then
`build/shen-joy` or `result/bin/shen-joy` under the sibling shen-joy checkout.

## The lisp builder

`LISP_IMPL` selects the implementation: `sbcl` (default), `clisp` or `ecl`.
`SHEN_BIN` overrides the shen-cl binary, `LISP_BIN` the Lisp itself. CCL is
unsupported, because no native Apple Silicon build exists.

Three implementation details cost real debugging and are still live:

- shen-cl's native `pr` override is `#+(or ccl sbcl)`, so other implementations
  need the optional stream primitives (`shen.write-string` and friends). The
  driver installs portable fallbacks when they are missing.
- Streams captured in a saved image are dead on restart under CLISP, so the
  image toplevel rebinds `*stoutput*` and `*stinput*` at startup.
- ECL cannot dump images at all. The driver compiles each module to an object
  file and links a real executable with `c:build-program`, replaying boot at
  program startup.

When the manifest says `needs-eval=true` the builder additionally stages
shen-cl's precompiled `compiled/compiler.lsp` into the artifact, so `eval-kl`
works at run time.

The builder compiles the synthesised `shen.initialise` as a handful of
chunk functions (`yggdrasil.initialise-1` ... `-N`, 40 init forms each)
called in order, rather than as one function. On the 42.2 kernel an
eval-capable slice keeps about 300 init forms, some 255 of them holding
closures (lambda-form entries and the typechecker's signature rules), and
SBCL 2.6.7 and 2.6.8 compile that single function into an image that
`save-lisp-and-die` cannot write (`post-GC failure ... Verify failed`).
`kernel.kl` itself is unchanged; the chunks run the same forms in the same
order.

`YGGDRASIL_SBCL_COMPRESSION=1` (any value other than empty or `0`) makes the
SBCL build save its image with `:compression t`. That needs an SBCL built with
`:sb-core-compression`; without it the build fails by name rather than writing
an uncompressed image. The compressed image is several times smaller and
starts more slowly, since the core is decompressed on every start.

## The scheme builder

`builders/scheme/build.sh` needs a shen-scheme **source** checkout
(`SHEN_SCHEME`, default `../shen-scheme`) for `src/compiler.shen`,
`scripts/build.shen` and the four runtime files it copies (`src/chez-prelude.scm`,
`src/primitives.scm`, `compiled/overrides.scm`,
`compiled/shen-scheme-extensions.scm`), all still present in shen-scheme 0.50.
It never needs `shen.boot` (0.50 has none; its runtime is
`petite.boot`/`scheme.boot` plus `lib/shen-scheme/shen-scheme/runtime.so`):
the artifact is compiled Scheme source run by `chez --script`. The binary
that runs the `kl->scheme` step is `SHEN_SCHEME_BIN` (default
`$SHEN_SCHEME/_build/bin/shen-scheme`); both the pyrex41 fork's `kernel-42.2`
build and the upstream 0.50 release binary have been verified to work there.
The step runs without `-q`, because on upstream 0.50 `-q` also silences the
file writes, and the builder fails by name if a `.scm` it wrote is empty.

## The C target

Shake first, then build. The shaker is Shen, not C.

```bash
yggdrasil build tests/fib.shen out/ --target c
# or, by hand, after a shake into out/:
builders/c/build.sh out out/app-c && out/app-c/app
```

The C target uses Shen-C v0.3.0 or newer. Each shaken KL definition is emitted
as native C, with explicit ownership and the independent reference-counted
runtime, including cycle reclamation. The compiler reads Yggdrasil's manifest
to select kernel/user files and the explicit initialization function, then
emits `app.c` and a Makefile and builds `<outdir>/app`.

The adapter registers manifest `fn=` arities after kernel initialization and
before user code, using the retained property-table helpers. It stages copies
of the selected KL files and leaves the original artifact unchanged. This
preserves `(arity user-function)` without requiring source-reflection helpers
that a small shake may omit.

The builder refreshes `bin/rc-build` with Shen-C's `Makefile.rc`. A C17 compiler,
make and Python 3 are required; Boehm, pkg-config and automatic Nix re-entry
are no longer used. `SHEN_C` names the compiler source checkout when invoking
the builder directly; the CLI uses `YGGDRASIL_SHEN_C_DIR` for that override.

The shaken kernel still comes from Yggdrasil's pinned community 42.2 sources.
Shen-C's own CLI bundles a separate S43 kernel reported as 43.1; selecting its
compiler/runtime does not replace the artifact's kernel. Stage 1 continues to
use a compatible 42.2 host. Shen-C stage-1 hosting is unqualified, so automatic
host fallback continues to skip it.

See the [RC integration qualification](shen-c-rc-20261018.md) for tested
fixtures and remaining platform limits. Hello, Fibonacci and user arity work.
The full-kernel `tc-interp` control typechecks and returns `normal-form = 7`;
its shaken form still omits `fix`, which the interpreter loads dynamically.
Use `--no-shake` for that fixture until its dynamic dependency set is closed.
Historical Boehm sizes, timings and typecheck failures are not evidence for
this backend.

## Running stage 1 on each host

Stage 1 is pure Shen, but it compiles your program to KLambda with the host's
`bootstrap` compiler, so the host must emit fully portable KL. On S42 eight
ports did: they produced a byte-identical `kernel.kl` and manifest against the
shen-cl reference, with user KL identical modulo gensym numbering. On 42.2
this has been re-verified for shen-cl (`kernel-42.2`, the reference), shen-go
(`kernel-42.2`, on `fib`, `prolog`, `metaeval` and `read-data`), shen-lua
(`kernel-42.2` checkout, on `fib`) and upstream shen-scheme 0.50 (on `fib`);
the other rows below are as measured on S42. Those measurements are history:
today the shaker loads the kernel vendored for the host's own `(version)` and
refuses a host whose kernel is not vendored ([versions.md](versions.md)).

The expression is always the same; only the launcher syntax differs. Write
`SHAKE` for `'(yggdrasil.shake ["prog.shen"] "out")'`.

| host | command | note |
|---|---|---|
| Shen/JIT | `shen-jit eval -q -l yggdrasil.shen -e SHAKE` | reference host. Every port below is on 43.4 since its 43.4 release; all but shen-erl and shen-julia were checked as hosts on `fib`. The notes are as first measured |
| shen-cl | `shen eval -q -l yggdrasil.shen -e SHAKE` | |
| shen-go | `shen eval -q -l yggdrasil.shen -e SHAKE` | the CLI's fallback host when shen-cl is missing |
| shen-lua | `bin/shen yggdrasil.shen -e SHAKE` | a `kernel-42.2` checkout (re-verified on `fib`); the published `0.11.x` LuaRocks rocks still carry S42.0 and would mix kernels; omit `-q` (see below) |
| shen-rust v0.1.2 | `shen-rust eval -l yggdrasil.shen -e SHAKE` | omit `-q`. The native host runs the deep call-graph walk on a 1 GB-stack thread. A wasm32 image built from a shake does not |
| shen-erl | `shen-erl eval -q -l yggdrasil.shen -e SHAKE` | |
| ShenScript | `node bin/shen.js eval -l yggdrasil.shen -e SHAKE` | slowest host, roughly 25 s |
| shen-julia | `shen-julia/bin/shen eval -l yggdrasil.shen -e SHAKE` | pre-create the output directory; the shake does not `mkdir` |
| shen-swift | `shen-swift/.build/release/shen-swift eval -q -l yggdrasil.shen -e SHAKE` | tree-walking KLambda interpreter, iOS-capable |
| shen-scheme 0.50 | `shen-scheme eval -l yggdrasil.shen -e SHAKE` | omit `-q` (see below); the REPL waits on stdin, so give it `</dev/null` |

The **`*hush*` caveat**: `-q` sets `*hush*`, and on **shen-lua**,
**shen-rust** and **shen-scheme** that silences the `pr` writes to the output
files, producing zero-byte artifacts. Omit `-q` on those three. shen-cl, shen-go, shen-erl,
ShenScript, shen-julia and shen-swift route `pr` to file streams regardless of
`*hush*`, so `-q` is harmless there. Dropping `-q` everywhere is the safe
default: it only adds a load-echo line to stdout, never to the artifacts.

`yggdrasil.shen` ends by setting `*hush*` to false, so since the move to 43.2 a
host using the kernel's `pr`, such as Shen/JIT, writes its files after `-q` too.

The CLI writes this invocation for you. `--host "<launcher>"` overrides the
launcher, and `--eval-style` says how the host takes the expression: `sub` (the
default) or `positional` for shen-lua. Use an absolute path for the LuaRocks
launcher, since the CLI runs it from a temporary shake directory.

## Environment variables

| variable | effect |
|---|---|
| `YGGDRASIL_HOST` | stage-1 host launcher argv, checked first. Whitespace-separated, for example `node /path/shen.js` |
| `BIFROST_SHEN_JIT` | the same, checked second |
| `YGGDRASIL_SHEN_<PORT>_DIR` | the sibling port checkout for a target, overriding `../<port>` |
| `YGGDRASIL_KEEP_TMP` | set to anything to keep scratch directories (host driver files, stage-2 build temp trees) instead of removing them after each run |

With neither host variable set, the CLI looks for `../shen-cl/bin/sbcl/shen`,
then `../shen-go/bin/shen`, then `../shen-go/shen`.

The port-directory variable names are per target in `builders.json`
(`dir_env`), and `js` is the one that does not follow the pattern:

| target | variable |
|---|---|
| `lisp` | `YGGDRASIL_SHEN_CL_DIR` |
| `lua` | `YGGDRASIL_SHEN_LUA_DIR` |
| `go`, `kl` | `YGGDRASIL_SHEN_GO_DIR` |
| `joy` | `YGGDRASIL_SHEN_JOY_DIR` (or `SHEN_JOY_BIN` for the compiler itself) |
| `rust` | `YGGDRASIL_SHEN_RUST_DIR` |
| `js` | `YGGDRASIL_SHENSCRIPT_DIR` |
| `julia` | `YGGDRASIL_SHEN_JULIA_DIR` |
| `scheme` | `YGGDRASIL_SHEN_SCHEME_DIR` |
| `swift` | `YGGDRASIL_SHEN_SWIFT_DIR` |
| `jit` | `YGGDRASIL_SHEN_JIT_DIR` |
| `erlang` | `YGGDRASIL_SHEN_ERL_DIR` |
| `truffle`, `truffle-native` | `YGGDRASIL_SHEN_TRUFFLE_DIR` |
| `c` | `YGGDRASIL_SHEN_C_DIR` |

Several builders also read a direct path variable of their own (`SHEN_C`,
`SHEN_ERL`, `SHEN_SCHEME`, `SHEN_SWIFT`, `SHEN_CL`); the CLI sets these from the
resolved sibling directory, so they matter only when you invoke a `build.sh` by
hand.

## Cross-platform notes

The CLI is a single static Go binary and runs on Linux, macOS and Windows. The
`go` CI job builds and tests it, including the helpers below and the embedded
`builders.json`, on `ubuntu-latest`, `macos-latest` and `windows-latest`.

Launcher resolution on Windows retries a path with each `PATHEXT` suffix
(defaulting to `.COM;.EXE;.BAT;.CMD`), so a host named `shen` finds `shen.exe`.
A resolved `.bat` or `.cmd` is wrapped in `cmd /c`, and a `.sh` (the lisp,
scheme, swift, erlang, c and joy stage-2 scripts) is wrapped in `sh`, which
needs a git-bash, WSL or MSYS `sh` on PATH.

Whether a given target's toolchain is installed is your environment's call, on
every platform.

## The Nix flake

[`flake.nix`](../flake.nix) supplies the Go CLI and the host-language
dependencies for every supported stage-2 target: Common Lisp (SBCL, CLISP, ECL),
LuaJIT, Go, Rust, Node, Julia, Chez Scheme, Swift, Erlang, Truffle/GraalVM, and
the C toolchain with Boehm GC. Systems are `aarch64-darwin`, `aarch64-linux` and
`x86_64-linux`.

```bash
nix develop                                # shell with the pinned toolchain
nix develop --command go test ./... -count=1
nix develop --command go run . targets
nix build                                  # just the CLI
```

The Shen implementations themselves remain sibling source checkouts, or paths
chosen with the `YGGDRASIL_SHEN_*_DIR` variables; Nix supplies their compilers
and runtime dependencies. Each port also has its own locked flake, so it can be
developed independently with `nix develop`. Unfinished Forth, HVM/inets, OCaml
and Odin ports have development flakes without being supported Yggdrasil
targets.
