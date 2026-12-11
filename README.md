# Yggdrasil

A tree-shaker for [Shen](https://shenlanguage.org). It takes a Shen program and
the ShenOSKernel 43.7 kernel, computes the reachable subset of the kernel's 731
functions, and emits that minimal slice as portable KLambda (`kernel.kl`,
`<prog>.kl`, and `yggdrasil.manifest.txt`).

Target ports (such as [shen-wasm](https://github.com/pyrex41/shen-wasm))
consume the emitted KLambda slice directly—Yggdrasil itself is target-agnostic.

## Stage-1 Shen Hosts

Yggdrasil (`yggdrasil.shen`) runs on any of the three supported stage-1 Shen
hosts:

- [`tizoc/shen-jit`](https://github.com/tizoc/shen-jit) (latest)
- [`pyrex41/shen-wasm`](https://github.com/pyrex41/shen-wasm)
- [`tizoc/shen-scheme`](https://github.com/tizoc/shen-scheme)

The CLI auto-detects sibling checkouts (`../shen-jit`, `../shen-wasm`,
`../shen-scheme`) or `PATH`, or you can set `$YGGDRASIL_HOST` / `--host`.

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

## Development

```sh
nix develop
go test ./...
```
