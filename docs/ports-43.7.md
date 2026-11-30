# Ports on 43.7: what ran

Integration run of 2026-11-30, macOS arm64: `scripts/parity-gate.sh --min-targets 1`
at Yggdrasil `9a38f2c`, one run per target and kernel, in a clean environment.
Hosts: Shen/JIT 0.13 (43.7 slices) and 0.5 (43.4 slices). Each port is its local
`kernel-43.7` branch. **None of these commits is pushed**, so `versions.json` and the
CI pins do not name them yet.

| target | port | revision in the run | 43.7 | 43.4 |
|---|---|---|---|---|
| `jit` | Shen/JIT releases | 0.13 / 0.5 | 12/12 | 12/12 |
| `lisp` | shen-cl | `9d9c115` | 12/12 | 12/12 |
| `lua` | shen-lua | `a0e5bfa` | 12/12 | 12/12 |
| `go` | shen-go | `0b5dc00` | 12/12 | 12/12 |
| `kl` | shen-go | `0b5dc00` | 9 pass, 3 not checkable | 9 pass, 3 not checkable |
| `js` | ShenScript | staged tree `7a97a5e` | 12/12 | 12/12 |
| `erlang` | shen-erl | `8f83d44` | 12/12 | 12/12 |
| `rust` | shen-rust | `0e170f9` | 12/12 | 12/12 |
| `c` | shen-c | `59ad3e2` | 12/12 | 12/12 |
| `swift` | shen-swift | `216346c` | 12/12 | 12/12 |
| `julia` | shen-julia | staged tree `b034a73` (1) | 12/12 | 12/12 |
| `truffle` | shen-truffle | `c00a9c1` (2) | 12/12 | 12/12 |
| `joy` | shen-joy | `9cbce8d` | `joy-sum` only | `joy-sum` only |

1. Now staged tree `1c561ea`; the difference is test runners and docs.
2. Now `2a72c70`; the difference is certification tests, a script and docs.

`kl` cannot check `read-data` or `stdin-sum` (it reads its program from stdin), and
`metaeval:kl` is a known gap in the gate. `joy` accepts a bounded subset; its other
fixtures skip. Not run: `truffle-native` in this run, `scheme` (not part of this
work), Linux, Windows, and any CI.

The previously pinned releases on 43.4 slices, same Yggdrasil commit: lua `9adc64f`
(from `.#set-43_4`) and js `272aa97` pass 12/12. **go `4b91705`, the current 43.4
pin, fails `dict-natives`** and stays broken for such programs until the shen-go
branch is merged and pinned.

## Rollout order

`tests/dict-natives.shen` fails on a 43.7 slice with the ports' released versions, so
the order matters:

1. Review, push and merge each port branch.
2. Record the merged revisions: `scripts/pin-target.sh`, `.github/shen-go.ref`,
   `.github/shen-rust.ref` (and the `v0.1.2` assertion in `rust_test.go` and
   `shen-rust.yml`), the `shen-c.yml` ref, `parity-gate.yml`.
3. Run Yggdrasil CI, then merge Yggdrasil.
4. Update Bifrost's `adapters.json` (kernel fields, install refs and notes).
