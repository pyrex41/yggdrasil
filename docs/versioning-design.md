# Version management and backwards compatibility (proposal)

Status: proposal, not implemented. Observations are from 2026-11-29, `555e385` (v0.4.0).

## Where we are

| combination on a 43.7 slice | state |
|---|---|
| Shen/JIT 0.11 host and target | pinned in CI (`go.yml`, `shen-jit-compat.yml`) |
| Shen/JIT 0.12 | in the `shen-jit-compat.yml` matrix |
| Shen/JIT 0.13 (latest) | builds, reports 43.7; `fib` and `read-data` match their goldens; **two fact tests fail** |
| `go`, `js`, `lua` targets | nightly parity gate passes; `js` and `lua` builders warn they are not certified for 43.7 |
| `jit` read-data slices, 0.12 and 0.13 | **reading `(define newfn X -> X)` is not refused** (should raise) |
| `rust` v0.1.2, `c` (43.4 runtimes) | their CI workflows pass at v0.4.0 |
| `truffle` | builder on the default branch **throws** unless the kernel is 43.4 or the legacy 42 string (read, not run) |
| `lisp`, `scheme`, `swift`, `julia`, `erlang`, `joy`, `kl` | no 43.7 run found; `docs/shen-jit.md` records most of them on 43.4 |

### A read-data bug on `jit`

`builders/jit/build.shen` replaces a slice defun with the port's whenever the names match.
That overrides read-data's raising stub for `shen.update-lambdatable`. Built from
`tests/read-data.shen` on 0.12 and on 0.13, `defmacro` and `synonyms` inputs are refused,
but `(define newfn X -> X)` is read and the program runs on. `docs/shake.md` lists that function among those replaced with
named errors. `TestReadDataSliceRefusesFormsThatEvaluate`
builds only `go`, so nothing catches it. 0.11 was not run. The likely fix is for read-data
cuts to win over port overrides, with that test extended to `jit`.

### Shen/JIT 0.13

`native_overrides` lacks `shen.input-h+` and `port_reads` lacks
`shen-jit.*around-typecheck*`. Adding the names changes no build: the builder reads the
port source. But 0.13's new `shen.input-h+` override also replaces a read-data stub, and
brings in `shen-jit.typecheck`:

| `tests/read-data.shen` | 0.12 | 0.13 |
|---|---|---|
| port / support defuns | 73 / 0 | 75 / 72 |
| executable bytes | 660656 | 728360 |

Support defuns run outside the manifest. The same fix should cover this.

## Three things are versioned

1. **Kernel** (43.4, 43.6, 43.7): the semantics, and the shake universe.
2. **Port release** (host or target): runtime, builder, and the facts in `builders.json`.
3. **Manifest schema** (`manifest-version=4`): the shaker-to-builder interface. It was 4 in
   v0.1.1, v0.2.0, v0.2.2, v0.3.0 and v0.4.0.

Today all of them are single literals, so moving one drops the previous one.

## Evidence that one shaker can serve several kernels

The 43.2→43.4, 43.4→43.6 and 43.6→43.7 retargets changed `yggdrasil.shen` only in the
version guard, call-graph cache name, two manifest writes and the copied port-reads list,
besides comments.

Prototype: v0.4.0's shaker, with the old `KLambda/` swapped in and five lines changed.

| kernel | host | compared with | identical outputs | different | refused by both |
|---|---|---|---|---|---|
| 43.4 | Shen/JIT 0.5 | v0.2.2 | 26 | 0 | 1 |
| 43.6 | Shen/JIT 0.8 | v0.3.0 | 26 | 0 | 1 |

This compares plain shakes of `tests/*.shen`. Stage-2 builds, `--prune-init`, `--trace` and
43.2 were not tried.

## Design

The model is a Stackage or nixpkgs snapshot: named sets of versions tested together, held as
data, with a lock. Add Kubernetes' habit of writing down the allowed skew.

### One table: `versions.json`

Read by Go (embedded, so `go install` users need no Nix) and by Nix (`builtins.fromJSON`).

```json
{
  "manifest": 4,
  "default": "43.7",
  "kernels": { "43.4": { "tag": "shen-43.4", "sha256": "…" } },
  "ports":   { "shen-jit": { "0.5": { "rev": "…", "hash": "…", "kernel": "43.4" } } },
  "sets": {
    "43.4": { "host": ["shen-jit", "0.5"],
              "targets": { "go": { "rev": "v1.7.0", "status": "unknown" } } }
  }
}
```

`status` uses `contract.go`'s words: `verified` needs a `checked_by`; otherwise `declared`
or `unknown`. A row starts `unknown` and CI earns it `verified`.

### Shaker

- Vendor `KLambda/<version>/` (about 370 KB each). `sync-kernel.sh` reads the table.
- Pick the kernel from the host's `(version)`; `--kernel` asserts it. Refuse versions not in
  the table. Pass the version into the cache name and manifest writes.
- Generate the default port-reads list from `builders.json`.
- Update the other readers of `KLambda/`: the `go:embed` pattern, the `*kernel*` paths in
  `yggdrasil.shen`, and `UNIVERSE` in `builders/jit/build.sh`. The last must follow the
  manifest's `kernel-version`, or support defuns come from the wrong kernel.
- Anything that does differ by kernel (primitives, eval cuts) moves into a per-kernel file
  when a kernel first needs it.

### Port facts

Key them by port version where a union is unsafe. `port_reads` for `jit` says a superset
only prunes less, so a union works. `native_overrides` is consumed by the builder checks and
lowering, and go's is compared both ways: treat it as per-version.

### Builder gates (in the port repos)

Hard-fail on an unknown `manifest-version`. Treat kernel skew as a warning, with the table
as the authority on which pairs are verified. The current literals in `js`, `lua` and
`truffle` have each drifted to a different answer.

### Nix: the lock and the matrix, not the semantics

- `packages.shen-jit-0_13` and so on from release source tarballs (0.13 built here with
  plain `make`; a sandboxed build is untried).
- `devShells.set-43_4`: host, pinned port sources, toolchains, and the
  `YGGDRASIL_HOST` / `YGGDRASIL_SHEN_*_DIR` variables.
- A small script bumps revisions and hashes in the table (`nix flake update` will not).
- `checks` and a CI matrix generated from the table. Full matrix on Linux CI.
- Port sources fetched by hash from the table, replacing `.github/*.ref`. One flake input
  per port version would grow badly and Go could not read it.
- Several builders write into the port checkout (`jit`, `c`, `rust`, `truffle`). Store paths
  are read-only, so each needs a prebuilt derivation or a writable copy.
- Derive the flake's package version; it says 0.2.2 under the v0.4.0 tag.
- Windows stays on release binaries and sibling checkouts.

`bifrost env` composes `path:` flakes from sibling checkouts, so it pins no port revision.
It could consume these sets later.

### Support policy

Support the latest kernel, plus every kernel that the newest release of a supported **host**
runs. Today that is 43.7 and 43.4. Only the stage-1 host must match the slice's kernel;
a target on another kernel (as `go`, `js` and `lua` are now) is a row to verify, not a
reason to keep a kernel. A kernel leaves when no supported host needs it. Old Yggdrasil tags
remain the fallback for anything older.

## Downstream: Bifrost

`yggdrasil-shake-parity` is restricted to hosts declaring 43.7, so accepting older hosts
does not make it compare across kernels. Only Shen/JIT declares 43.7, so it has little to
compare; a second case for 43.4 would restore the cross-host check.

## Order of work

1. Fix the `jit` read-data refusal and extend its test.
2. `versions.json` and kernel selection for 43.4 and 43.7; golden test against v0.2.2 output.
3. Shen/JIT 0.13: update facts, run the full suite.
4. Nix hosts, then `go`, `js`, `lua` sets; generate CI from the table.
5. Remaining targets, one row at a time. Fix builder gates.

## Open decisions

- The support policy above, or a fixed window.
- Port derivations in Yggdrasil (recommended: the table is here) or in Bifrost.
