# Yggdrasil

A program can list a function, ask for its arity and still fail to call it.
[What Can a Shen Program See?](research/paper.pdf) follows that failure from
a three-line observer to the kernel initializer. The [replay guide](research/README.md)
includes the frozen sources, measured results and limits of the proofs.
For checked deletion see the [strict manual](verification/strict.md).

A tree-shaker for [Shen](https://shenlanguage.org). It takes a Shen program and
ShenOSKernel 43.9 by default, computes which functions to retain,
and emits the slice as portable KLambda (`kernel.kl`,
`<prog>.kl`, and `yggdrasil.manifest.txt`).

Target ports (such as [shen-wasm](https://github.com/pyrex41/shen-wasm))
consume the emitted KLambda slice directly—Yggdrasil itself is target-agnostic.

## Standalone use

The binary includes a Shen/Go worker running the compiled Shen shaker.
Use `yggdrasil shake tests/fib.shen out/ --host builtin` to select it
explicitly. Automatic selection keeps external host precedence and falls
back to the worker when none is installed. See [self-hosting](docs/self-host.md)
and [kernel reproduction](docs/kernel-rebuild.md).

Both the built-in worker and external launchers use the
[in-memory compiler layer](compose/README.md). Keep the export directory
separate from the source directory. The original top-level yggdrasil.shen
is a reference implementation that writes intermediate .kl files beside
the input when loaded directly.

The POSIX bundle includes the Fibonacci qualification source. Set
`BIFROST_YGGDRASIL_DIR` to its extracted directory to run Bifrost's
heavy parity comparison without a Yggdrasil checkout. Supply the two
external Shen launchers being compared. The bundled compiler leaves the
source directory unchanged.

## Stage-1 Shen Hosts

Yggdrasil (`yggdrasil.shen`) runs on any of the three supported stage-1 Shen
hosts:

- [`tizoc/shen-jit`](https://github.com/tizoc/shen-jit) (latest)
- [`pyrex41/shen-wasm`](https://github.com/pyrex41/shen-wasm)
- [`tizoc/shen-scheme`](https://github.com/tizoc/shen-scheme)

The CLI auto-detects sibling checkouts (`../shen-jit`, `../shen-wasm`,
`../shen-scheme`) or `PATH`, or you can set `$YGGDRASIL_HOST` / `--host`. The host
selects the kernel. Use Shen/JIT 0.24 for 43.9 or a compatible 43.7 host. For shen-wasm, use
`YGGDRASIL_HOST="tsx /path/to/shen-wasm/scripts/shen-wasm-cli.mjs"`, since its CLI
needs `tsx`.

## Portable Shen output

```sh
yggdrasil source app.shen standalone.shen --host /path/to/shen-jit
bifrost run standalone.shen --impl shen-scheme
# Or select a configured Bifrost adapter as the host
yggdrasil source app.shen wasm-output.shen --host 'bifrost exec shen-wasm'
```

Use a new output name in an existing directory. The source command follows
leading literal `(load "relative.shen")` forms in dependency order and copies
the remaining source bytes with newlines between files. It checks cycles,
duplicate loads, and conflicting basenames. Later and computed loads remain
runtime dependencies. Bundling does not prune functions or embed a runtime.

## Usage

```sh
# Shake a Shen program into a portable KLambda slice
yggdrasil shake tests/fib.shen out/

# Typecheck under (tc +) before shaking
yggdrasil shake tests/typed-ok.shen out/ --typecheck

# Ask whether a program is pure enough to need no Shen environment
# (docs/closed-profile.md). Says why if not. shake also writes the slice
yggdrasil check --closed tests/fib.shen
yggdrasil shake --closed tests/fib.shen closed-out/

# Explain why a kernel function is in the slice
yggdrasil why tests/fib.shen shen.cons?

# Dump Datalog EDB facts for verification
yggdrasil facts tests/fib.shen facts-out/

# List supported kernels and stage-1 hosts
yggdrasil kernels
```

[Shen Programs Without Shen](research/closed-profile/paper.pdf) explains the
closed profile and what it guarantees.

Compare Shen source and exported KLambda in [four THORN launch configurations](examples/thorn/README.md).

See [the optional Maude example](examples/maude/README.md) to rewrite an exported conditional and check both versions with Shen/JIT.

## Development

The module includes the pinned ShenOSKernel 43.9 and 43.7 inputs and licenses.
Run `go install .` with Go 1.27 from a source checkout. Once Go dependencies
are cached, no additional downloads are needed. See
[docs/versions.md](docs/versions.md).

The source bundler is defined in
[`compose/layers/source`](compose/layers/source) and generated with
[shen-compose 0.4.0](https://github.com/tizoc/shen-compose/releases/tag/v0.4.0).
The generated Shen layer is embedded and used only by `yggdrasil source`; normal
builds, tests, and execution do not need shen-compose installed. To regenerate
or check it, run `go generate .` or `sh scripts/compose.sh --check`.

```sh
nix develop          # optional
go test ./...
```

## Shen release bundles

Only a v-prefixed tag can publish. A manual run on a branch exercises
qualification without publishing. The release workflow requires the six
standard archive smoke tests and all four POSIX builds. It stages the
Linux and macOS Shen bundles on x86-64 and arm64 as additional assets,
preserving the standard archive names.
For releases containing these assets, download all four `yggdrasil-posix-*.tar.gz`
files and `posix-checksums.txt` to the same directory. Run
`shasum -a 256 -c posix-checksums.txt`, extract the archive for your
platform and run `./yggdrasil-single`. You can copy this Go-free executable
alone and rename it to `yggdrasil`. The release build needs writable temporary storage.
For the original directory launcher, keep the files together and run
`./yggdrasil`. See [POSIX packaging](docs/posix-bundles.md).
The standard archives use the separate `checksums.txt` file.

### Windows Shen package

Choose `yggdrasil-shen-windows-x86_64.zip` or `yggdrasil-shen-windows-arm64.zip`
and verify it against `windows-checksums.txt`.
Copy `yggdrasil-single.exe` alone and run `.\yggdrasil-single.exe kernels`.
You can rename it to `yggdrasil.exe`. The executable includes the Shen/JIT
runtime and requires no Go, PowerShell script or separate DLL installation.
On Windows 11 Arm the arm64 package runs natively. The x64 package
also runs under emulation. For the Arm build, CI compiles Shen/JIT 0.16
from the verified source archive using [LLVM-MinGW](https://github.com/mstorsjo/llvm-mingw/releases/tag/20261215)
and uses the x64 composer at build time. The package check verifies the
PE machine type for the runtime, both executables and both DLLs.

The standalone launcher requires a writable temporary directory that
allows executable images and DLLs. It writes a worker, adapters and
arguments there, waits for the worker to finish and removes them. Abrupt
termination or a locked file can leave a `shen-win-*` directory containing
command arguments. Keep the licenses when redistributing. For the directory
version extract the entire ZIP and run `.\yggdrasil.ps1 kernels`.

The Windows qualification job compares two clean builds and tests the
extracted ZIP from a separate Unicode working directory on each supported runner.
Tagged releases require this job alongside the standard and POSIX checks.
