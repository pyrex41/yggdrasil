# Ports on 43.7: what ran

Integration run of 2026-11-30, macOS arm64: `scripts/parity-gate.sh --min-targets 1`
at Yggdrasil `9a38f2c`, one run per target and kernel, in a clean environment.
Hosts: Shen/JIT 0.13 (43.7 slices) and 0.5 (43.4 slices). Each port is its local
`kernel-43.7` branch. The revisions below are the ones that ran; merged revisions follow in
[Merged and pinned](#merged-and-pinned).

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
pin, fails `dict-natives`** and is replaced below.

## Merged and pinned

As of 2026-11-30. `tests/dict-natives.shen` fails on a 43.7 slice built by a port's
earlier release, so a port is safe for 43.7 only from its merge below.

| target | merged | revision | pinned in `versions.json` |
|---|---|---|---|
| `go`, `kl` | shen-go#69 | `56bba02` | 43.4 and 43.7, run from the Nix sets: 12/12 |
| `lua` | shen-lua#105 | `e61517a` | 43.7, run from the Nix set: 12/12 (43.4 stays on `9adc64f`) |
| `lisp` | shen-cl#35 | `2b0e305` | not yet |
| `erlang` | shen-erl#10 | `b8c3501` | not yet |
| `rust` | shen-rust#39 | `8094582` | not yet; CI still checks out v0.1.2 |
| `swift` | shen-swift#13 | `1d92d86` | not yet |
| `joy` | shen-joy#5 | `8930045` | not yet |

Each of those merges has the same file tree as the branch head that was pushed.
`js`, `julia`, `c` and `truffle` are not merged. Until `js` is, a 43.7 `js` build
from ShenScript's default branch can lose dictionary keys.

## Remaining

1. Merge the other four ports.
2. Pin the rest with `scripts/pin-target.sh`, and move `.github/shen-rust.ref` (with
   the `v0.1.2` assertion in `rust_test.go` and `shen-rust.yml`) and the `shen-c.yml`
   ref.
3. Update Bifrost's `adapters.json` (kernel fields, install refs and notes).
