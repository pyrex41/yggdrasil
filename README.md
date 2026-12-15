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

The ShenOSKernel 43.7 sources are pinned in `versions.json` (release tag and archive
SHA-256), not vendored. `nix develop` and `nix build` fetch them by that hash; without
Nix, run `scripts/sync-kernel.sh` before `go build` / `go test`. See
[docs/versions.md](docs/versions.md).

```sh
nix develop          # or: sh scripts/sync-kernel.sh
go test ./...
```
