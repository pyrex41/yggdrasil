# What can a Shen program see?

A utility wants to print the number of names exported by Shen.

```shen
(output "~A~%" (length (external shen)))
```

Suppose we also ask whether the macro registry is empty.

```shen
(output "~A ~A~%" (empty? (value *macros*)) (length (external shen)))
```

Why should asking a second question change the answer to the first?

## Before the fix, on 43.9 and Shen/JIT 0.24

We inspected the registrations written to the exported initializer. Each row
uses the same application bytes for its full and experimental exports.

| Application | Full exports | Reduced exports | Reduced macro registry |
| --- | ---: | ---: | --- |
| Count exports | 278 | 78 | empty |
| Inspect macros | 278 | 78 | empty |
| Both | 278 | 79 | empty |
| Both plus an unused definition returning eval | 278 | 278 | populated |

The registry itself is registered in the full initializer in all four cases.
In the combined program, the reference to `*macros*` keeps that symbol in the
export list. The optimizer separately decides whether to keep its contents by
looking for `macroexpand`. Adding the unused reference to `eval` changes the
mode governing both decisions.

A function name remains observable as data even when no call can reach its
body. Agreement between graph algorithms cannot establish table preservation.
Use the full export as a comparison point when investigating a discrepancy.
We also built fresh standalone images on macOS arm64 using the study's
bare JIT adapter. Of 13 pairs, six succeeded identically and three failed
identically. Four differed. The export count changed from 278 to 78,
macro emptiness from false to true, and the combined answer from false 278
to true 79. The computed call to shen.printF failed only in the slice.
Both manifest-selected and fixed eval support reproduced the differences.
See [raw observations](../evidence/jit024/).

The experimental driver stubs feature, namespace and programmable pattern
initializers and supplies its own entry point. It is limited to these
fixtures. It cannot establish equivalence to stock Shen or qualify other
ports.

Three further probes show why a manifest needs careful interpretation.
`init-order=checked` is a static diagnostic. A conditional setter can occur
earlier in the source and never execute. Even when both programs fail in the
same way, the transformation may have preserved behavior.

## After the fix

A mention of `external`, `shen.external-symbols` or `*macros*` now selects
the untrimmed mode before the optimizer computes its roots. This keeps
the registries and their dependencies. Declared data readers using those
observations are refused because the previous reader transformation
removes a public name. Silently switching to a reader that can evaluate
input would violate the data-only intent.

| Standalone observations | Before | After |
| --- | ---: | ---: |
| Matching successes | 6 | 9 |
| Matching failures | 3 | 3 |
| Discrepancies | 4 | 1 |

At the table-repair checkpoint the combined probe printed `false 278` on both sides. All three
initialization probes report `checked-weak`. The remaining discrepancy
was the computed call. The [new replay](../research/README.md) retains all
callable targets for dynamic fn and arity queries, closing that difference. The strict checker refuses the example. See the
[post-fix observations](../evidence/jit024/corrected/).

A second experiment isolates definition deletion. The [strict path](strict.md)
removed 16 of 739 definitions, reducing kernel Kλ from 339,680 to 336,298
bytes (1.0%). The same 16 definitions disappeared for all six inputs.
Fibonacci, Hello, recursive symbolic substitution, export counting, macro
inspection and the combined probe all matched their full images under
both builder policies. These were selected examples, so their success rate
does not estimate coverage across arbitrary programs. See the
[strict observations](../evidence/jit024/strict/).

## A first proof

Consider unary functions over natural numbers with literals, the argument,
direct recursive calls and a zero test. A certificate supplies a set of kept
names. The root and all kept bodies must call only kept names. Both function
environments must agree on every kept body.

By induction on evaluation depth, the two environments yield equal results.
At a call, the argument has the same result by induction. Closure selects an
identical body and permits the induction hypothesis again. A conditional
chooses the same branch. The HOL4 theorem covers every input and every fuel
bound, including exhaustion. It assumes total function environments.

The Shen prototype uses finite rows and checks retained identifiers against
the input. Its relationship to the HOL4 predicate remains open. Neither
artifact currently models Kλ boot, effects, exceptions or reflection.
No release extraction is certified. See the [proof roadmap](PLAN.md).

## Replay

Install Go 1.27, Python 3, GNU Make and HOL4 K14. Use a fresh destination
for the source build or set YGGDRASIL_HOST to an installed v0.24 executable.

```sh
sh scripts/sync-kernel.sh
sh .github/build-shen-jit.sh "$PWD/.tools/jit024" 0.24
export YGGDRASIL_HOST="$PWD/.tools/jit024/build/shen-jit"
make baseline counterexamples checker-test
sh scripts/observer-images.sh "$PWD/.tools/jit024" "$(mktemp -d)/pairs"
make hol4-prove HOLMAKE=/absolute/path/to/Holmake
```

The observer tests keep the pre-fix data and require corrected probes to match their full references.
The checker tests include identity, deletion, stale witnesses, changed
bodies, missing callees, duplicate definitions and unsupported evaluation.
The proof target uses a fresh temporary directory on every run.
