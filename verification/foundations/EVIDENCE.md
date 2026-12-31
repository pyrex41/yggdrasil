# Evidence supplement · 30 December 2026

**No end-to-end judgment has passed.** This supplement records narrower
results against the [execution plan](../T01-T18.md). The earlier source
manifest includes the original ledger, so these results live beside it.
The frozen manifests still verify. [Candidate measurements and added proofs](CANDIDATES.md) extend the original work below. See [replay instructions](README.md).

## T01 · canonical byte grammar

[bytes.shen](bytes.shen) operates on byte lists. [decode.py](decode.py) uses
a separate regex lexer and iterative stack. Input consists of one or more
top-level lists. Adjacent children have one ASCII space. Each top-level
form ends with two LF bytes for KL or one LF for the structured manifest.
Atoms contain 1–256 printable ASCII bytes excluding whitespace, parentheses,
backslash and double quote. Double-quoted payloads allow printable ASCII
except quote and backslash, plus LF, 16 and 17. No escapes. Limits are
400,000 bytes and 512 list levels. Offsets start at zero and exclude the end.
Quoted nodes in Shen identify payloads by span in the original bytes.

[bytesScript.sml](bytesScript.sml) proves unique canonical tokenization,
prefix consumption, unique nested parsing and full reconstruction under
a fixed separator. The tree relation has no code execution rule. The
implementation comparison covers every preorder node, atom spelling and
span on the full kernel, application and structured manifest of each
control. Python re-encodes each tree, checks the text manifest against the
ordered structured fields and independently identifies 397 actions per
control matching the archived [inventory](../boot/evidence/actions.jsonl).
739 definitions include the initializer. The additional two-file example
uses a synthetic second call. It exercises parsing and ordering only.

Open work includes semantic token categories, complete manifest typing,
the other contract, bootstrap, witness and proof files, and proving both
parsers implement the grammar. Only the pinned exports enter the image
study. The experimental reader does not replace v1.

## T02–T03 · identity and goal construction

[snapshot.py](snapshot.py) captures a bounded, flat inventory relative to
an open directory descriptor. It checks file identity, type, link count,
size and metadata across reads, retains immutable byte strings, and compares
ordered name/byte pairs before exposing private staging. The consumer
uses that copy. Tests cover links, aliases, replacement at open, replacement
after capture and interruption followed by retry. The directory parent,
process and private staging area are trusted. Metadata checks cannot
provide an atomic cross-file snapshot under arbitrary concurrent writes.

In [chainScript.sml](chainScript.sml), handoff_exact proves the readback
of a released association list supplies the checked sequence to any
reader. The model assumes immutable private storage and checks byte
equality directly. OS refinement, atomic destination publication, the
production Go builder and independent full proposition construction are open.

## T04–T07 and T10–T15 · direct-1

[from-bytes.shen](from-bytes.shen) decodes ordered kernel definitions
and a shared application. Names are shen.initialise or yg. followed by
lowercase ASCII letters. Definitions are nullary. A body is true or a
right-nested sequence of do, one nullary call, and another body. The
application is a nonempty sequence of nullary calls. Boot runs first.
There are no implicit callbacks or external services in this abstract
machine. Unrecognized syntax refuses. This profile is separate from
the real JIT.

K14 permits arbitrary byte names for the direct machine. inventory_unique
proves row and call identity from the bytes. align_sound proves that the
functional alignment check implies ordered deletion and retained closure.
checked_observations proves equality for normal completion, missing binding
and silent divergence over all finite step bounds. Missing binding is
unreachable under the closure requirement. The proof covers no real
exception handlers, streams, heap, higher-order values or adaptive strategy.

The explicit kernel witness removes yg.a and yg.b, keeps yg.start and
the recursive yg.live and executes a nonempty boot. concrete_checked
also rejects reversed drops and a live incoming call. concrete_diverges
and concrete_returns prove the outcomes for two applications. The proof
of Shen implementation correspondence is still open.

## T05–T09 · real dispatch

[dispatch.json](dispatch.json) is a shared regression expectation checked
against both exports. Counts include application definitions when reached.
Edges follow named heads at matching arity. External pairs are unresolved
name/arity pairs. Dynamic sites are offsets in the caller's file.
The analysis walks both branches. Skipping delayed bodies deliberately
omits work that callbacks or handlers may perform.

| Root | Delayed bodies | Definitions | Dynamic sites | External pairs |
|---|---|---:|---:|---:|
| Boot | Included | 654 | 125 | 41 |
| Application | Included | 296 | 15 | 35 |
| Boot | Skipped | 172 | 11 | 34 |
| Application | Skipped | 161 | 11 | 34 |

The shortest dynamic application path runs through shen.app,
shen.arg->str and shen.vector->str. In [printerScript.sml](printerScript.sml)
the abstract traversal cannot visit a vector in plain recursive data.
Substitution preserves that invariant. Fibonacci returns a number in
the model. A nested vector is a positive control for vector reachability.
[applicationScript.sml](applicationScript.sml) relates the two exact
application files to a first-order expression fragment by canonical
rendering and unique decoding. The replay compares the theory literals
with the exported bytes and rejects a modified argument or replacement
symbol. invoke_fib proves the recurrence under a sufficient recursion
bound. invoke_sub proves agreement of successful calls with recursive
substitution. both_slices and bounded_print_safe establish the printer
input values and exclude vectors in these two abstract traversals.
The evaluator uses natural arithmetic and conflates exhaustion and
failure as NONE. It does not execute the actual kernel printer, model
port arithmetic or prove general compilation correctness. Neither graph
traversal is a certificate of reachable calls.

## T08 · signatures

The 167 installations following the empty signature reset use distinct
keys. The experiment replaces the enclosing do at [294860, 339448)
with the reset alone. It leaves the other definitions intact. The
result is 295,112 bytes for both controls, saving 44,568 bytes each.
These signature-only experiments exceed the 169,840-byte ceiling by 125,272 bytes. **Verified
savings from this rule are zero.**

[signaturesScript.sml](signaturesScript.sml) proves append order for
fresh keys over total typed association lists with preconstructed values.
Hiding the suffix requires a continuation insensitive to the table and
the final return. Two observers distinguish any nonempty distinct
installation list from the reset. This does not model closure allocation,
malformed entries, native overrides, aliasing or reentry.

The [execution record](experiment.txt) includes default and forced
evaluator support. Both original manifests already request evaluator
support. Every row runs twice. The two original applications print
the expected results with or without the suffix. On Fibonacci an appended
table probe reads present versus empty. A second probe calls the
initializer again and inspects its return, with the same difference.
The probes are explicit changes to the application under the study adapter.
They falsify unrestricted removal. No proof currently excludes both
observations in the original programs.

## T16–T18 · remaining gate

The K14 check is independent of the native tests. No theorem transfers
K14 acceptance to the hosted Shen verifier or the packaged executable.
The next proof boundary is to interpret decoded calls, conditionals and
closures in a common operational semantics, derive the value invariant
at the printer and the continuation restrictions at boot, then replay
against exact port and application contracts. The independent proof
reader, substitution soundness, compiler correspondence, distinct reduced
kernels, performance qualification and distribution package remain open.
