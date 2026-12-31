# Experimental replay of an overwritten boot assignment

On 30 December 2026 both fresh 43.9 full exports reproduced the
[pinned file inventories](controls.json). Each has a 339,680-byte
kernel and the same [397 ordered actions](evidence/actions.jsonl).
All intervals are zero-based, half-open byte offsets into kernel.kl.

| Input | Natural writes | Direct reads | Opaque | Safe drops | Bytes saved |
|---|---:|---:|---:|---:|---:|
| Fibonacci | 7 | 0 | 390 | 0 | 0 |
| Symbolic substitution | 7 | 0 | 390 | 0 | 0 |
| Fibonacci with planted overwrite | 8 | 0 | 390 | 1 | 27 |

The seven targets are `shen.*gensym*`, `shen.*failure-inferences*`,
`shen.*maxinferences*`, `*maximum-print-sequence-size*`, `shen.*call*`,
`shen.*infs*` and `shen.*prolog-memory*`. All are distinct. Direct read
counts exclude nested operations. Every opaque action may read or modify
any cell, fail or interact with the host. It ends the search for a
dominating overwrite. All final cells remain observable, including by
native code. Booleans, list literals, registrations, aliases, computed
right-hand sides and calls receive no special exemption.

## What was checked

The original controls had no candidate. Following NEXT.md, a separate
fixture inserts a discarded `(set shen.*gensym* 7)` immediately before
the existing `(set shen.*gensym* 0)`. The first form occupies bytes
[267470,267491) and the second [267496,267517). Removing the extra do
frame including its closing delimiter restores the exact full reference.
This reverses a planted edit. Neither application became smaller.

1. The adapter requires the pinned ordered manifest pair, kernel and single
   application. It snapshots ordinary files and checks hashes before Shen
   parses them. The first manifest supplies the application name. The second
   and all remaining contents are bound by exact identity. The Shen decoder
   traverses the parsed initializer and independently tracks raw byte spans.
   Reconstruction includes all separators and the terminal newlines.
2. The Shen producer runs yl.plan on the adjacent pair with slot 0 live.
   The [inert witness](evidence/certificate.json) binds both ordered file
   lists, rule, port, slot, offsets and decisions. Replay reconstructs the
   authorized edit against the reference and invokes yl.replay. Mutation
   checks cover changed files, ordering, trailing syntax, a changed value,
   effects, an intervening read, witness fields and invalid native steps.
3. A fresh HOL4 K14 build uses a separate ML reader to locate every action
   and compare both controls and the fixture against the Shen spans. It
   checks the unchanged context and exact do-frame edit. The kernel proves
   unseen_correct and accepted_replay for the typed functional checker.
   accepted_observations gives equality of projected executions. The raw
   operand strings instantiate decoded_pair and artifact_context. The
   latter permits an arbitrary suffix observing the entire modeled store.
   See [the replay log](evidence/audit.txt).
4. The [image records](evidence/images.json) cover two runs per side for
   both manifest-selected and forced evaluator support. All printed
   `fib 20 = 6765` with exit 0 and empty stderr. Both policies enabled
   evaluation here. They do not constitute distinct evaluator behaviors.

## Scope

The modeled port runs sequentially. Both operands are small exact natural
constants. Updating the same existing global is total, emits no event,
invokes no hook and cannot interleave with another observer. The first
result is discarded. A failure, callback or native read between writes
would invalidate this argument. Later operations can depend on the entire
equal store. Their behavior is not formalized as a KLambda machine here.

Python file binding, the Shen reader and runtime, SML file parsing and
the image builder remain trusted. The two-form HOL decoder recognizes
only the audited operands. No theorem yet refines general KLambda bytes
or executable Shen success to the abstract relation. This is restricted
evidence for T01–T03, T08 and T17. All end-to-end obligations remain
UNKNOWN. The experiment leaves deletion-v1 and the release CLI unchanged.

## Reproduce

From the repository root, use the native 0.24 host, K14 and the disposable
0.24 builder prepared by research/replay.sh. The second path must contain
build/runtime and the prepared lowering tools. Use a fresh output path.

```sh
export YGGDRASIL_HOST=/absolute/path/to/shen-jit
export HOLMAKE=/absolute/path/to/Holmake
work=$(mktemp -d)
sh verification/boot/run.sh "$work/test" /absolute/path/to/prepared-builder
cmp verification/boot/evidence/actions.jsonl "$work/test/audit/actions.jsonl"
cmp verification/boot/evidence/certificate.json "$work/test/audit/certificate.json"
cmp verification/boot/evidence/images.json "$work/test/images.json"
```

The next research question is whether a signature installation can be
omitted without changing a table query, an exception or a port observation.
Keep the 50% and distinct-kernel criteria unchanged.

Two clean builds produced byte-identical inventories, witness and image
observations. In an additional negative K14 replay, advancing just the
first recorded start offset from 267254 to 267255 caused the independent
ML reader to reject the artifact before saving a theorem. K14 Holmake
SHA-256 was 0b193719d7dcb03119aa6c2ad330e1c8fab54ed8838e33a124d435ee85814321.
