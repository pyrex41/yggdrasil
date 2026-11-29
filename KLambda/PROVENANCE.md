# Kernel provenance

Each directory here holds the sixteen `.kl` files of one community
**ShenOSKernel** release, vendored byte for byte from
[Shen-Language/shen-sources](https://github.com/Shen-Language/shen-sources), with
that release's `LICENSE`. `../versions.json` records each tag, commit and archive
SHA-256; `scripts/sync-kernel.sh` fetches and verifies them.

| kernel | tag object | commit |
|---|---|---|
| 43.4 | `40fd335893cf7caf4c3a285e122ea0de06696430` | `f34b307b490880eedcfe1f5e5d3cc24ca3d2602e` |
| 43.7 | `4112f674b3d22a962324564b512bfcc2f9ee90ae` | `7b1d1305a4acab575cffda344c6048b14b0e37c7` |

The universe is the fifteen core files and `init.kl`; the standard library and
extensions remain outside it. Manifests record `kernel-version=`. Call graph caches
are kernel-specific.
The S43.1 distribution maintained separately by Mark Tarver is a different lineage.
