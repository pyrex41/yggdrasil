# Rebuilding the pinned kernel

`scripts/sync-kernel.sh` installs the exact, verified KLambda shipped by the
ShenOSKernel release. `scripts/kernel-rebuild.sh` is the independent source
path. It verifies the same archive hash, extracts the Shen sources into a
scratch tree, optionally applies a shen-compose layer, then invokes the
release's `make.shen` with a stage-1 Shen host.

The archive, tag and commit are pinned in `versions.json`. The generated files
are never copied into the repository automatically. This keeps upstream
sources pristine and makes review of every generated difference explicit.

## Baseline rebuild

Use Shen/Scheme 0.51 (bootstrap kernel 42.2) to compile release 43.7.

```sh
out=$(mktemp -d)
scripts/kernel-rebuild.sh --version 43.7 \
  --host /path/to/shen-scheme \
  --output "$out"
for f in KLambda/43.7/*.kl; do cmp "$f" "$out/klambda/${f##*/}"; done
```

The release archive's checksum is checked before extraction. A mismatch,
unknown version, missing host, failed compiler invocation or generated diff is
an error requiring investigation. On hosts whose compiler emits fresh gensym
names, compare parsed definitions and execute the generated kernel as a
separate semantic check. Do not normalize arbitrary digits in KLambda text.

## Composed rebuild

Pass a directory containing `manifest.shen` and feature files. Each feature
must target an individual `sources/*.shen` file and explain its upstream
reason. The composer output is staged separately before compilation.

```sh
out=$(mktemp -d)
scripts/kernel-rebuild.sh --version 43.7 \
  --host /path/to/shen-scheme \
  --compose /path/to/shen-compose \
  --layer layers/common-kernel \
  --output "$out"
```

The output receipt includes the pinned release tag and archive hash. Record the
ordered layer list, composer version and source-tree hash alongside any
accepted generated artifact. Use `shen-compose --check` in CI to detect drift.

The pinned KLambda remains Yggdrasil's runtime input until a composed rebuild
has passed source review, generated-file comparison, initialization checks,
cross-host qualification and downstream execution. Kernel changes must update
`versions.json`, provenance and the qualification evidence together.

## Current qualification result

The source-only path was run twice from the pinned 43.7 archive with an
identity compose layer targeting `core.shen`. Both runs produced the same
source-tree digest (`99dcf7edde9676993bf2c533827f0d9e689a534093da05f465ad1a9f75282e54`)
and identical receipts. This proves archive verification, layer ordering and
source emission are reproducible.

The full source-to-KLambda path is reproducible with the pinned Shen/Scheme
stage-1 host. Two clean builds, each after deleting the archive's prebuilt
`klambda/` directory, produced identical files and all sixteen kernel files
matched `KLambda/43.7` byte for byte. This is the upstream release recipe from
`Makefile` and `make.shen`.

Shen/JIT 0.16 remains incompatible with this source-generation path. It raises
`shen.<name> is sealed and cannot be redefined`, so the script fails closed for
that host. This is a host/source-generation compatibility issue. It does not
invalidate the Shen/Scheme reproduction. A newer Shen/JIT host can be added as
another independent qualification lane once it accepts the release source.

Shen/JIT's own upstream pattern is useful here. Its `Makefile` pins a bootstrap
host and kernel archive, records generated-file hashes, and tests every kernel
override against the stock kernel. Its `docs/overrides.md` records each native
replacement and its reason. Shen/Scheme similarly keeps source overrides in a
dedicated layer. Yggdrasil should adopt those records for any composed kernel
profile and keep the pinned release as the oracle until a compatible host
passes the full comparison.

The kernel rebuild workflow compiles twice with Shen/Scheme 0.51 after
composition, compares the receipts and fresh outputs, and checks all 16
runtime files against the release. The stage-1 development host for running
the shaker is independent of this bootstrap compiler.
