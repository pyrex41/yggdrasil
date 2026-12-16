# Yggdrasil

Yggdrasil is a portable Shen program. Use `source` to combine a Shen
application into one runnable Shen file, or `shake` to export its reachable
ShenOSKernel functions and program as KLambda. The Go launcher embeds
the source and kernel files and runs your chosen Shen host.

Target ports (such as [shen-wasm](https://github.com/pyrex41/shen-wasm))
consume the emitted KLambda slice directly—Yggdrasil itself is target-agnostic.

## Stage-1 Shen Hosts

Yggdrasil (`yggdrasil.shen`) runs on any of the three supported stage-1 Shen
hosts:

- [`tizoc/shen-jit`](https://github.com/tizoc/shen-jit) (latest)
- [`pyrex41/shen-wasm`](https://github.com/pyrex41/shen-wasm)
- [`tizoc/shen-scheme`](https://github.com/tizoc/shen-scheme)

Use `--host` or `YGGDRASIL_HOST` to select a 43.7 host or the 43.9 THORN build. Existing paths
can contain spaces. Otherwise the CLI checks `BIFROST_SHEN_JIT`,
`BIFROST_SHEN_SCHEME` and `BIFROST_SHEN_WASM`, sibling checkouts and PATH.
For WASM, point at `scripts/shen-wasm-cli.mjs`. The launcher looks for
tsx in that checkout before searching PATH.

## Portable Shen output

```sh
yggdrasil source app.shen standalone.shen --host /path/to/shen-jit
bifrost run standalone.shen --impl shen-scheme
# Or select a configured Bifrost adapter as the host
yggdrasil source app.shen wasm-output.shen --host 'bifrost exec shen-wasm'
```

Use a new output name in an existing directory. The source command follows
leading literal `(load "relative.shen")` forms in dependency order and copies
the remaining source bytes with newlines between files. It shares the
shaker’s checks for cycles, duplicate loads and conflicting basenames.
Later and computed loads remain runtime dependencies. Bundling does not
prune functions or embed a runtime. For an adapter registry in another
directory, export its absolute path as `BIFROST_ADAPTERS`.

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

### Standard build

With the [kernel inputs](#kernel-inputs) in place, run `go build -o yggdrasil .`.
This includes the source bundler. No shen-compose installation or download
is needed for normal builds, tests or execution.

### Optional layer development with shen-compose

The [source layer](compose/layers/source/bundle.shen) adds the bundler to
the original shaker in `yggdrasil.shen`. Edit the layer to change bundling.
[shen-compose 0.4.0](https://github.com/tizoc/shen-compose/releases/tag/v0.4.0)
generates only its added definitions. The CLI embeds the generated Shen file
and loads it for `source` only. The manual Go workflow offers an
optional layer check. Push and pull request builds skip that download.

```sh
go generate .                   # rebuild the layer with shen-compose on PATH
sh scripts/compose.sh --check   # verify the generated Shen matches
```

Set `COMPOSE` to the executable path if needed. For a single combined Shen
file to load manually, run `shen-compose --config compose.shen --output DIR`
with a separate existing directory. Keep `compose/generated` for the
layer-only output from `go generate`.

### Kernel inputs

The ShenOSKernel 43.7 and 43.9 sources are pinned in `versions.json` (release tag and archive
SHA-256), not vendored. `nix develop` and `nix build` fetch them by that hash; without
Nix, run `scripts/sync-kernel.sh` before `go build` / `go test`. See
[docs/versions.md](docs/versions.md).

```sh
nix develop          # or: sh scripts/sync-kernel.sh
go test ./...
```
