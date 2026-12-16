# Kernel provenance

Nothing under `KLambda/<version>/` is vendored in git. Each such directory holds the
sixteen `.kl` files of one community **ShenOSKernel** release from
[Shen-Language/shen-sources](https://github.com/Shen-Language/shen-sources), byte for
byte, with that release's `LICENSE`. `../versions.json` pins each release's tag,
commit and archive SHA-256. Three paths write the directory, all checked against
that hash:

- `scripts/sync-kernel.sh`, which downloads and verifies the release archive;
- the Nix package (`preBuild`), from a `fetchurl` of the same archive;
- the Nix devShell (`shellHook`), the same way.

| kernel | tag object | commit |
|---|---|---|
| 43.7 | `4112f674b3d22a962324564b512bfcc2f9ee90ae` | `7b1d1305a4acab575cffda344c6048b14b0e37c7` |
| 43.9 | `93dd8c9817790a3ffd2c177986d09c7a7286688e` | `27b73d288dfc82e198173b6d7b6689a1cfcb0011` |

The universe is the fifteen core files and `init.kl`; the standard library and
extensions remain outside it. Manifests record `kernel-version=`. Call graph caches
are kernel-specific. Kernel 43.4 was supported until 2026-12-11 (v0.2.2 and earlier).
The S43.1 distribution maintained separately by Mark Tarver is a different lineage.
