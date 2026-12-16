# Versions and backwards compatibility

Three things are versioned, and they move separately.

| | what it fixes | where it is recorded |
|---|---|---|
| kernel | the semantics, and the universe a shake draws from | `versions.json` (release tag, commit, archive SHA-256) |
| port release | a host or target runtime, its builder, its facts | `versions.json`, `builders.json` |
| manifest schema | what a stage-2 builder reads | `manifest-version`, 4 since v0.1.1 |

[`versions.json`](../versions.json) is the one table. The CLI embeds it,
`scripts/sync-kernel.sh` and `flake.nix` read it, and `versions_test.go` checks the
kernel directories and host rows against it. `yggdrasil kernels` prints it.

## The kernel is pinned, not vendored

Yggdrasil supports ShenOSKernel **43.7** (default) and **43.9**. Its `.kl` files are not in git.
`versions.json` pins the release by tag, commit and archive SHA-256, and the binary
embeds both kernel directories at build time:

```bash
nix build                    # fetchurl by that SHA-256, unpacked into KLambda/ in preBuild
nix develop                  # shellHook writes both kernel directories (a no-op once it is there)
sh scripts/sync-kernel.sh    # without Nix: curl, verify the SHA-256, extract
```

`go build` and `go test` need both kernel directories first; `go:embed` fails without it, so
`go install github.com/pyrex41/yggdrasil@…` does not work. CI runs
`scripts/sync-kernel.sh` after checkout.

## Choosing a host

The stage-1 host decides the kernel: the shaker loads `KLambda/<(version)>/` and
refuses a host whose kernel is not there, so a 43.4 host is refused. `--kernel 43.7`
on `shake`, `build` and `run` asserts it. Hosts on 43.7: Shen/JIT 0.16 and 0.18, shen-scheme,
and shen-wasm (`YGGDRASIL_HOST="tsx /path/to/shen-wasm/scripts/shen-wasm-cli.mjs"`,
after `npm run bootstrap:shen` in that checkout).

## Support policy

43.4 was dropped on 2026-12-11; v0.2.2 and earlier tags remain for it. We keep 43.7
for the existing Scheme, WASM and JIT hosts, and 43.9 for the optional
THORN prover on [Shen/JIT PR 28](https://github.com/tizoc/shen-jit/pull/28).
Select the latter with `--host /path/to/build/shen-jit-thorn --kernel 43.9`
when shaking a THORN problem. The [example](../examples/thorn/README.md)
pins the tested fork commit and compares stock and compiled searches.

Only the stage-1 host must run the slice's kernel. A target whose runtime is on
another kernel is a combination to verify, and an unverified one can be wrong
without saying so: ports on 43.4 build 43.7 slices that lose dictionary keys
(`tests/dict-natives.shen`), because 43.5 changed which bucket a key goes in.

## A row's status

| status | meaning |
|---|---|
| `verified` | `checked_by` names what ran |
| `declared` | stated, not checked |
| `unknown` | not established |

## Compatibility held by tests

- `shen-jit-compat.yml` runs one job per Shen/JIT release in the table.
- Each compatibility job runs the Go test suite with that release as its host.

## Adding things

**A kernel.** Put it in `versions.json` (tag, commit, archive SHA-256), run
`scripts/sync-kernel.sh` (it removes `KLambda/` directories no longer listed),
move the hosts to it, and run the tests with one of them.

**A host release.** Add its row. CI builds and tests it.

**A target release.** `scripts/pin-target.sh KERNEL TARGET REPO REV` records the
revision and hash as `declared`. Run the parity gate, then record `checked_by`.

## Limits

- The Nix sets pin only targets whose build leaves the port checkout alone (`go`,
  `lua`). `jit` comes from the host. The others need sibling checkouts.
- Nix covers Linux and arm64 macOS. Windows uses release binaries.
- Stage-2 builders live partly in the port repositories; their kernel and manifest
  checks are theirs. What was run against which port revision is in
  [ports-43.7.md](ports-43.7.md).
