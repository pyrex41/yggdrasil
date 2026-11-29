# Versions and backwards compatibility

Three things are versioned, and they move separately.

| | what it fixes | where it is recorded |
|---|---|---|
| kernel | the semantics, and the universe a shake draws from | `KLambda/<version>/` |
| port release | a host or target runtime, its builder, its facts | `versions.json`, `builders.json` |
| manifest schema | what a stage-2 builder reads | `manifest-version`, 4 since v0.1.1 |

[`versions.json`](../versions.json) is the one table. The CLI embeds it,
`scripts/sync-kernel.sh` and `flake.nix` read it, and `versions_test.go` checks the
kernel directories, sets, row statuses and CI host pin against it. `yggdrasil kernels` prints it.

## Choosing a kernel

The stage-1 host decides: the shaker loads `KLambda/<(version)>/` and refuses a host
whose kernel is not there. `--kernel V` on `shake`, `build` and `run` asserts which
one you meant, and removes the slice if the host disagrees.

```bash
nix develop .#set-43_4        # CLI, Shen/JIT 0.5, pinned go and lua targets
yggdrasil run prog.shen out/ --target go --kernel 43.4
```

Without Nix, point `YGGDRASIL_HOST` at a host on that kernel and the
`YGGDRASIL_SHEN_*_DIR` variables at matching port checkouts. A release's single
executable can host a shake but cannot build the `jit` target.

## Support policy

The latest kernel, plus every kernel that the newest release of a supported host
runs: today 43.7 and 43.4. Only the host must match the slice's kernel. A target on
another kernel is a row to verify, not a reason to keep a kernel. A kernel leaves
when no supported host needs it; older Yggdrasil tags remain for anything earlier.

## A row's status

| status | meaning |
|---|---|
| `verified` | `checked_by` names what ran |
| `declared` | stated, not checked |
| `unknown` | not established |

## Compatibility held by tests

- On a 43.4 host the shaker writes what v0.2.2 wrote, for the fixtures in
  `testdata/shake-43.4-v0.2.2.sha256` (`go test -tags golden434`).
- `shen-jit-compat.yml` runs one job per Shen/JIT release in the table.
- Releases whose lowerer is one file (0.5) are built by `builders/jit/build-pre0.8.sh`,
  the v0.2.2 builder. Releases between 0.5 and 0.11 are not in the table.
- `builders.json` lists for `jit` are the union over releases; the tests require
  coverage of the checkout, so a union passes on each. `go`'s `native_overrides` is
  compared both ways and describes one release at a time.

## Adding things

**A kernel.** Add it to `versions.json` (tag, commit, archive SHA-256), run
`scripts/sync-kernel.sh`, add a host and a set, and run the tests with that host.
The last four moves needed no shaker logic; if one does, give that kernel its own file.

**A host release.** Add its row. CI builds and tests it.

**A target release.** `scripts/pin-target.sh KERNEL TARGET REPO REV` records the
revision and hash as `declared`. Run the parity gate, then record `checked_by`.

## Limits

- The Nix sets pin only targets whose build leaves the port checkout alone (`go`,
  `lua`). `jit` comes from the host. The others need sibling checkouts.
- Nix covers Linux and arm64 macOS. Windows uses release binaries.
- Stage-2 builders live partly in the port repositories; their kernel and manifest
  checks are theirs.
