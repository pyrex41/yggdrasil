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

| target | merged | revision | `versions.json` 43.7 row |
|---|---|---|---|
| `go`, `kl` | shen-go#69, released v1.9.0 | `56bba02` | verified from the Nix sets, 43.4 and 43.7 |
| `lua` | shen-lua#105, released v0.14.0 | `e61517a` | verified from the Nix set (43.4 stays on `9adc64f`) |
| `lisp` | shen-cl#35 | `2b0e305` | verified (1) |
| `js` | ShenScript#21 | `81c2959` | verified (1) |
| `erlang` | shen-erl#10 | `b8c3501` | verified (1) |
| `rust` | shen-rust#39 | `8094582` | verified (1); CI checks out v0.2.0 (`23265ee`) |
| `c` | shen-c#31 | `d64801e` | verified (1); `shen-c.yml` checks out v0.7.0 (`6da7262`) |
| `scheme` | shen-scheme#15 | `9aa804e` | verified (3), 43.4 and 43.7 |
| `swift` | shen-swift#13 | `1d92d86` | verified (1) |
| `joy` | shen-joy#5 | `8930045` | verified for `joy-sum` (1) |
| `julia` | shen-julia#19 | `cd4990a` | declared (2) |
| `truffle` | shen-truffle#10 | `a3cda85` | declared (2) |

1. The merged file tree is the one in the run above.
2. The merged tree differs from the one that ran, so the row is not marked verified.
3. Added after the run above: upstream 0.55 plus `SHEN_KERNEL` selection. On
   Yggdrasil `9ec4e3a`, 10 of 12 fixtures pass on each kernel; `metaeval` and
   `read-data-eval` are capability skips, since this target's artifacts cannot
   evaluate code.

shen-truffle was merged with its CI red: the GraalVM 25.2 download in
`graalvm/setup-graalvm` fails, on the previous master too. Its CI steps passed
locally on both kernels, including the native build, with GraalVM CE 25.2.4 from
Nix on macOS arm64. shen-truffle#11 has since removed that workflow.

Bifrost 0.7.0 carries these ports and the kernel selection.

## `lisp` moved to the official shen-cl

2026-12-03. The `lisp` row now pins `8c6dcdf`, upstream master after
[#72](https://github.com/Shen-Language/shen-cl/pull/72) (REPL end of input),
[#75](https://github.com/Shen-Language/shen-cl/pull/75) (build-time control stack
size) and [#74](https://github.com/Shen-Language/shen-cl/pull/74) (large constant
literals as quoted data) merged. At Yggdrasil `c53c2a1` the parity gate passes 12
of 12 on macOS arm64 with that commit built with SBCL 2.6.7, and `go test ./...`
passes. The default stack is still SBCL's 2MB; build with
`make build-sbcl SbclControlStack=64MB` for deeper recursion.

The row first moved to the official shen-cl on 2026-12-02, at `5bafcfc` (after
[#73](https://github.com/Shen-Language/shen-cl/pull/73), 3.2.0 on 43.7), in place of
the fork's `2b0e305`.
