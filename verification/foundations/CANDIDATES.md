# Experimental extraction · 30 December 2026

**The kernel size target passes on both candidates. Semantic qualification
remains UNKNOWN.** These temporary study images use the original application,
the original full-export manifests and the bare-image adapter. The manifests
still describe the full reference. This experiment does not produce a
distributable bundle or enable deletion-v2.

| Kernel bytes | Fibonacci | Symbolic substitution |
|---|---:|---:|
| Full reference | 339,680 | 339,680 |
| After boot edits alone | 325,441 | 325,658 |
| After ordered deletion | 152,609 | 152,826 |
| Reduction from full | 55.073% | 55.009% |
| Ceiling | 169,840 | 169,840 |
| Ordinary extraction | 19,535 | 19,752 |
| Gap to ordinary | 133,074 | 133,074 |

[Exact kernel hashes, dynamic sites and registrations](candidates.json) ·
[Execution record](experiment.txt) · [Reproduction](README.md)

## Two separate transformations

1. Start with the full 739 definitions. In the initializer replace the
   macro assignment with an empty table and filter the 183 ordered lambda
   installations using keys selected by ordinary extraction. Keep every
   occurrence of a selected key. Preserve the entire signature suffix,
   206 arity pairs, export installation and other actions. **This step is
   unproved.** The original initializer has 397 actions. The candidates
   have 246 and 249.
2. Use the ordinary retained names as seeds. Restore original bodies,
   including shen.f-error, and follow named calls through both conditional
   branches, handlers and closures. This restores 244 definitions beyond
   the ordinary 82. Both candidates retain 326 definitions. There are
   413 ordered deletions, including the mutually calling shen.<bterm> and
   shen.<bterms>. No retained named call targets a deletion. Computed
   calls and port roots still need separate justification.

The [739-byte witness](ordered.witness) uses one K or D per definition.
[Shen](ordered.shen) checks both parsed inventories and compares complete
retained byte slices including quoted data and both terminal LF bytes.
[K14](orderedScript.sml) proves soundness, length, completeness and
lookup preservation outside the dropped set for the functional row model.
The independent [bundle adapter](../hol4/bundleScript.sml) replays both
specific deletions using the intermediate kernel as the left side.
Both systems must reject using the full unedited left side. Controls
also cover truncation, trailing decisions, unknown decisions, changed
bytes, reordering, error rewriting and a deleted live callee. The adapter's
line splitting and the host-to-model correspondence remain trusted.

The 217-byte difference comes from lambda registrations. Fibonacci alone
keeps +, - and cn. Symbolic alone keeps and, cons, cons?, hd, simple-error
and tl. All non-initializer rows are identical between these candidates.
An earlier diagnostic used the entire ordinary initializer, yielding
98,719 and 98,936 bytes. It lost the signature table, so the current
experiment restores it.

## What distinguishes the images

The two original applications gave their expected output. Appending a
metadata observer changes the application. Its results show why general
equivalence cannot be inferred from the original outputs.

| Image | Signatures | Macros | Lambda for + | Lambda for cons |
|---|---|---|---|---|
| Both full exports | Present | Present | Present | Present |
| Fibonacci candidate | Present | Empty | Present | Absent |
| Symbolic candidate | Present | Empty | Absent | Present |

[metadataScript.sml](metadataScript.sml) models two nested association
lists with arbitrary bucket collisions and repeated keys. It proves that
filtering preserves a lookup if its registration key is kept or the
property differs. A previously absent property on a dropped key provides
a distinguishing observation. This model omits property-vector aliases,
allocation, iteration order, counts and native effects. The concrete
controls agree with the modeled distinction.

## Call obligations

- Both candidates still have 15 syntactic dynamic sites. The original
  application graphs each have 296 reachable definitions by named edges.
  Replacing the vector output branch with a marker in the full kernel
  leaves 19 application-reachable definitions and no computed calls in
  that graph. [Shen](graph.shen) and [Python](graph_check.py) compare
  all [names and arities](application-graph.json). The marker is a probe
  only. Neither candidate modifies the printer.
- [routeScript.sml](routeScript.sml) decodes the exact original and
  instrumented printer definition, whose original span is [188326,188573).
  It proves the same dispatch trace for vector-free fixture inputs at
  every modeled print limit. It includes symbol reentry from the
  formatting error handler. A nested vector changes the observed output
  from [<<>>] to [VECTOR-HIT]. The call from the handler still needs a
  proof that gensym returns a symbol or propagates failure.
- The [conditional boot inventory](boot-paths.json) gives 67 definitions
  on the full and both candidate kernels under explicit premises. It defers
  initializer lambdas, excludes vector printing and the error branches
  of shen.set-lambda-form-entry, shen.assoc-set, shen.map-h and
  shen.prodbutzero, and resolves the callback in shen.map-h as string->n.
  The hashkey model proves the callback maps singleton byte strings
  correctly. The incoming callers and arities are checked independently
  of the table of edges. Proving the premises for reachable states,
  including aliases and later invocation of stored closures, remains open.
  This conditional count cannot close T05–T07.

## Port and output

[port.json](port.json) binds ten source files and 31 primitive name/arity
pairs to the 0.24 study builder. The mapping is source evidence. It does
not certify the runtime binary. Stock src/port/kernel/writer.shen overrides
pr with a bulk writer. In both bare images, changing the first byte in
shen.write-chars changed the first output character to !. The stream
control observes false for char-stream?, catches write-string and invalid
byte errors, verifies suppression under *hush* and distinguishes mixed-case
symbols. Both link policies run with evaluator support on these exports.

[outputScript.sml](outputScript.sml) proves equality of the indexed
write loop with an ordered byte protocol for any strategy responding to
the previous history and next byte. It covers acknowledgement, error,
waiting, empty output and suppression. [formatScript.sml](formatScript.sml)
connects the two bounded fixture evaluations to that protocol and proves
the expected byte sequences under successful formatting. It assumes a
single stream, maxseq 20, normal decimal and symbol conversion and working
in-range byte indexing. It does not prove the loaded implementation,
general stream behavior, scheduling, exception propagation or boot.
