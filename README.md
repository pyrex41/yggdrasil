# Yggdrasil

A tree-shaker for [Shen](https://shenlanguage.org). It takes a Shen program and
the ShenOSKernel 43.7 kernel, computes the reachable subset of the kernel's 731
functions, and emits that minimal slice as portable KLambda (`kernel.kl`,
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
must run kernel 43.7. For shen-wasm, use
`YGGDRASIL_HOST="tsx /path/to/shen-wasm/scripts/shen-wasm-cli.mjs"`, since its CLI
needs `tsx`.

## Usage

```sh
# Shake a Shen program into a portable KLambda slice
yggdrasil shake tests/fib.shen out/

# Typecheck under (tc +) before shaking
yggdrasil shake tests/typed-ok.shen out/ --typecheck

# Explain why a kernel function is in the slice
yggdrasil why tests/fib.shen shen.cons?

# Dump Datalog EDB facts for verification
yggdrasil facts tests/fib.shen facts-out/

# List supported kernels and stage-1 hosts
yggdrasil kernels
```

Compare Shen source and exported KLambda in [four THORN launch configurations](examples/thorn/README.md).

See [the optional Maude example](examples/maude/README.md) to rewrite an exported conditional and check both versions with Shen/JIT.

## Development

The module includes the pinned ShenOSKernel 43.7 inputs and license.
Run `go install .` with Go 1.27 from a source checkout. Once Go dependencies
are cached, no additional downloads are needed. See
[docs/versions.md](docs/versions.md).

```sh
nix develop          # optional
go test ./...
```

## Shen release bundles

Only a v-prefixed tag can publish. A manual run on a branch exercises
qualification without publishing. The release workflow requires the six
standard archive smoke tests and all three POSIX builds. It stages the
Linux x86-64, Linux arm64 and macOS arm64 Shen bundles as additional assets, preserving the standard archive names.
For releases containing these assets, download all three `yggdrasil-posix-*.tar.gz`
files and `posix-checksums.txt` to the same directory. Run
`shasum -a 256 -c posix-checksums.txt`, extract the archive for your
platform and keep the directory intact. Run `./yggdrasil` from that directory.
The standard archives use the separate `checksums.txt` file.
