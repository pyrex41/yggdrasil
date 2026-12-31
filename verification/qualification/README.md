# Experimental v2 manual

**Both applications remain UNKNOWN.** For the full contract see
[the approved plan](plan.md), [the authoritative ledger](../ledger.md)
and [the research report](paper.pdf). The empirical manuscript and four
prior inventories remain unchanged. The [baseline](baseline.md) records
the starting revision and tool identities.

## Replay

Use the checkout root, GNU Make, the Go module dependencies, a prepared
43.9 Shen/JIT 0.24 source and build tree, Python, Typst and HOL4 K14.
Set PREPARED_JIT_024 to the absolute location of that tree and HOLMAKE to
the absolute K14 binary. The host variable takes a single executable path.

```sh
export PREPARED_JIT_024 HOLMAKE
export YGGDRASIL_HOST="$PREPARED_JIT_024/build/shen-jit"
"$YGGDRASIL_HOST" --version
make preservation-clean
make preservation-qualification
```

The first make command reconstructs from the two local inventories, uses
a fresh Go build cache and replays structural checks, independent HOL4
audits, controls, live images, PDF comparison, archival experiment and Go
suite. The host, module cache and tool installations remain external inputs.
The second command repeats reconstruction and returns nonzero for missing
theorems and independent qualification. A build failure before the status
report is a replay failure. The decision command cannot issue PROVED.

For individual checks use `make preservation-native`,
`make preservation-audit`, `make preservation-mutations`,
`make preservation-applications` and `make preservation-paper`.
`make preservation-refinement` reports the open T16 and T17 gates and
exits nonzero. `make preservation-benchmarks` prints fresh launch data.
The archived measurements.json contains the three-trial results used by
the paper. Rebuild the manuscript with
`typst compile --creation-timestamp 1798675200 verification/qualification/paper.typ verification/qualification/paper.pdf`.

## Inspect the artifacts

Use a fresh directory. Each v2 command intentionally exits 1. Production
writes a research bundle on STRUCTURAL, never an accepted deployment.
Inspect status as well as the exit code. REFUSED indicates that admission
or replay failed. No fallback runs.

```sh
d=$(mktemp -d)
go build -o "$d/yg" .
"$d/yg" shake --strict --certificate-version 2 tests/fib.shen "$d/fib"
"$d/yg" shake --strict --certificate-version 2 experiments/observers/symbolic.shen "$d/symbolic"
for app in fib symbolic; do
  "$d/yg" verify --certificate-version 2 --json "$d/$app"
  "$d/yg" verify --certificate-version 2 --hol4 --json "$d/$app"
  python3 -B verification/dispatch/analyze.py "$d/$app/reduced" "$d/$app/application"
done
```

Shen reconstructs the edits, emits the fixed structural derivation and
checks ordered deletion. The Go wrapper selects source pins and snapshots
the seven bundle files. Normal v2 CLI replay requires neither Python nor
a prover. Use a trusted parent directory and prepared host. The private
snapshot does not establish atomic publication, race freedom during path
lookup, builder refinement or cryptographic provenance. The new GNUmakefile
includes the historical Makefile. The separate Go entry hook intercepts
explicit certificate version selection so the pinned launcher remains intact.

## Evidence and missing judgments

The same gaps apply to both original programs under the portable reference.
Bare JIT observations are empirical. Stock overrides remain unqualified.
No complete reviewer sign-off exists. The initial independent review found a
seven-site undercount. The replacement lexical pass traverses computed
operators, checks nested applications and verifies all 15 complete spans
against the archived ledger. An argument hint is not an origin proof.

| Goals | New replay evidence | Required next derivation |
|---|---|---|
| T01–03 | decoderTheory ordered_unique, ordered_roundtrip, source_span, kernel_rows_unique and ordered/check.py | Concrete byte instances, numeric interpretation, immutable builder handoff and locally reconstructed proposition |
| T04 | structuralTheory structural_lookup, structural_binding, no_trailing_bytes | Relate the changed initializer to the original bytes and establish the structural premises for both snapshots |
| T05–07 | dispatch/real_check.py and computed argument inventory | Operational KLambda frames, closed transition invariant and all indirect arities, including callbacks and handler reentry |
| T08 | heapTheory related_mutation, fresh_allocation, hidden_allocation and registrationsTheory filtered_resolve | Prove live address injection, alias closure, macro invisibility and all 397 actions from actual initial states |
| T09 | foundations/port.json and applications/live_benchmark.py | Primitive results, failures, representation, effects and original printer branches |
| T10–14 | behaviorTheory guarded_step, guarded_prefix, adaptive_behavior | Two distinct decoded programs, full unwinding, terminal values and strategies on visible histories |
| T15–17 | certificates/kernel.shen and structuralTheory | Semantic composition, abstract proof soundness and Shen execution refinement including resource refusal |
| T18 | clean.py, extensions.sha256 and measurements.json | Complete mutation coverage, independent review and fresh replay of the final semantic theorems |

The heap proofs assume opaque captures. The alias theorem assumes closure
of retained keys. The abstract behavior theorem assumes one code map and
an inductive safety predicate. No application discharges these assumptions.
The registry-restored variants still omit registrations and exceed half
size. Keeping the full kernel is the conservative reference. Machine-code
verification remains DEFERRED.
