# Kernel provenance

The source distribution includes the sixteen unmodified KLambda inputs
and LICENSE from the [ShenOSKernel release](https://github.com/Shen-Language/shen-sources).
This lets Go embed them without a pre-build download. The tag, commit and
release archive SHA-256 are pinned in `../versions.json`. Regenerate with
`sh scripts/sync-kernel.sh` in a clean checkout. CI compares the snapshot
with both the verified release and the [composed source build](../docs/kernel-rebuild.md).

| kernel | tag object | commit |
|---|---|---|
| 43.7 | `4112f674b3d22a962324564b512bfcc2f9ee90ae` | `7b1d1305a4acab575cffda344c6048b14b0e37c7` |
| 43.9 | `93dd8c9817790a3ffd2c177986d09c7a7286688e` | `27b73d288dfc82e198173b6d7b6689a1cfcb0011` |

The universe is the fifteen core files and `init.kl`; the standard library and
extensions remain outside it. Manifests record `kernel-version=`. Call graph caches
are kernel-specific. Kernel 43.4 was supported until 2026-12-11 (v0.2.2 and earlier).
The S43.1 distribution maintained separately by Mark Tarver is a different lineage.
