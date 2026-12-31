#set document(title: "What Can a Shen Program See? Tree Shaking in a Reflective Programming Language")
#set page(paper: "us-letter", margin: (x: 23mm,y: 21mm), numbering: "1",
  header: text(size: 8pt, fill: rgb("116863"))[YGGDRASIL   /   LANGUAGE IMPLEMENTATION #h(1fr) RESEARCH DRAFT   ·   30 DEC 2026])
#set text(size: 11pt)
#set par(leading: 0.72em)
#set heading(numbering: "1.")
#show heading: set text(fill: rgb("116863"))
#let teal = rgb("116863")
#let rust = rgb("ad492f")
#let gridtable(..args) = table(stroke: (bottom: 0.45pt + luma(190)), inset: 5pt, ..args)
#text(size: 26pt,weight: "bold")[What Can a Shen Program See?] \
#text(size: 17pt)[Tree Shaking in a Reflective Programming Language]

#block(fill: rgb("edf5f3"), inset: 11pt)[
*Abstract.* A Shen program can count the functions it could call without calling any of them. An extractor that deletes unreachable code can therefore change a result before the first dynamic call. We isolate two independent causes in initialization, demonstrate a further failure after restoring the tables, and compare aggressive extraction with deletion alone. A controlled graph experiment locates most of the remaining size opportunity in initialization. The evidence supports a restricted deletion argument. General preservation remains open.]

= Introduction
Consider the following program.
```shen
(output "~A~%" (length (external shen)))
```
It asks for a number. Adding a question about the macro registry changes that number in an early slice. Why should a second read change what the first one sees? To distinguish a change of platform from an optimizer defect we need three executions.

#align(center)[#box(width: 28%,fill: teal,inset: 7pt)[#text(white)[Stock JIT \
309 exports]] $arrow.r$ #box(width: 28%,fill: teal,inset: 7pt)[#text(white)[Full portable \
278 exports]] $arrow.r$ #box(width: 28%,fill: rust,inset: 7pt)[#text(white)[Early slice \
78 exports]]]
#text(size: 9pt)[Figure 1. The first comparison changes the host facilities. The second changes the kernel under the same driver. Counts are for the one-question program.]

= The original Yggdrasil
Mark Tarver's Yggdrasil 1.0 asks how much of Shen must accompany a standalone program. Shen already lowers to KLambda, a small common language. Specializing that portable layer lets existing ports share the extraction work. The remaining work includes selecting definitions, preserving an ordered boot program and describing the primitives a builder must supply. A graph of names addresses only part of this task.

We use *measured* for a recorded run, *reproduced* for a repeated observation, *checked* for acceptance by a specified test or checker, *proved* for a theorem in its stated model, *refused* for a rejected request and *open* for a missing justification.
#pagebreak()
= A disappearing namespace
The historical stock list has 31 extra names ahead of the portable list, covering channels, isolates and modules. In contrast, the early optimizer filtered the portable list by name reachability. Asking about the macro registry made its own name reachable. The filtered list gained exactly that entry, bringing the count to 79. A separate test for macro expansion emptied the registry. Even an unused reference to eval could switch extraction mode and restore both answers.

Hold the application, all definitions and evaluator support fixed. Replace only registrations in the full initializer with their early sliced counterparts. The historical measurements for the combined question separate the two causes.

#gridtable(columns: (1fr,auto,auto), [Replaced registrations],[Macros empty?],[Exports],
[Neither],[false],[278],[Macro only],[true],[278],[Export list only],[false],[79],[Both],[true],[79])
The first repair retained observable tables. The combined program again printed `false 278`. The following experiment tests a stronger interpretation of that success.

= A function that exists but cannot be called
Find the symbol whose printed name is “sum” in the export list. Request its function and apply it to the list 1, 2, 3. No interning operation occurs in this program. The full image prints 6. The audited slice reports an undefined function while its manifest says `computed-names=none`.

A second program constructs the name from a string and catches lookup errors. Both processes exit successfully. Their printed records disagree.

#gridtable(columns: (1fr,auto,auto,auto),[Audited image],[Listed?],[Arity],[Result],
[Full],[true],[1],[6],[Slice],[true],[1],[missing],[Slice with unused mention],[true],[1],[6])
The unused definition mentions sum as data. This brings the body and lambda registration back into the slice. In an isolated arity query the answer changes from 1 to −1. The combined query had hidden that defect by forcing retention of metadata.

These tests suggest three contracts. Enumeration observes order and membership. Inspection observes properties of the selected symbol. Invocation additionally requires a registered callable, executable body and dependencies. A useful test suite varies these demands independently.
#pagebreak()
= The pure case
For a closed first-order fragment take a finite map of distinct definitions. Assume immutable bodies, fixed primitive behavior, no name inspection and only direct calls. Start with the entry calls. Repeatedly add callees of newly reached bodies until the frontier is empty. Each identifier enters once, even when two functions call one another. With indexed adjacency and membership, traversal costs $O(V + E)$ time and $O(V)$ auxiliary space beyond the graph.

Why does deletion work here? Relate states with identical local values, current control and continuations whose code refers only to retained functions. Primitive steps have the same operands. Each call finds the same body and closure keeps its outgoing calls inside the set. Returns restore related continuations. Thus every finite prefix agrees in both directions, including a final error. An infinite execution has matching prefixes of every length. This argument depends on the fragment's assumptions. The mechanized stack result below covers lookup traces only.

= The initialization problem
There is no need to search factorially many permutations. Keep source order. For instance, writing 1, reading, then writing 2 makes both writes observable if the final value is requested. Omit the read and the first literal write can disappear. A backward pass starts with observable final cells. A read makes its cell live. A retained unconditional literal assignment kills the previous demand. Removing a computed right-hand side could also remove an error or I/O, so the literal restriction matters.

The historical diagnostic counted a setter in an untaken branch, missed a forced thunk and missed a helper read. All three programs fail on both sides. Changing their label from `checked` to `checked-weak` improved the warning. Inserting a second helper restored the misleading strong label. A possible read must propagate through the entire reachable call group. A possible write cannot discharge a requirement for a guaranteed earlier assignment.

= Reflection
A compile-time expansion can leave no runtime dependency on its macro. Runtime expansion can consult an ordered registry. Even a program that never expands a macro can ask whether that registry is empty. Strict extraction allows direct emptiness and length queries but refuses the registry itself. Printing the procedure in its first entry was accepted before this repair. This exposed an unsupported observation, with no demonstrated strict execution difference. Unrestricted evaluation, unresolved dispatch and weak initialization evidence also warrant refusal under this contract.
#pagebreak()
= The port boundary
A builder registers primitives, installs definitions, runs initialization and then transfers control to the application. It must agree on symbol identity, evaluation support, streams, errors and any host reads of globals. A Common Lisp reader that folds case can collapse distinct KLambda symbols before execution. Set the intended case convention before reading, then load two functions differing only in case and check each result independently. Common Lisp qualification remains open. The stock extension prefix in Figure 1 illustrates why a full portable export needs its own host test.

= Experimental results
The corpus deliberately targets failure modes. Frequencies describe these programs only. For each pair we compare application and stdin hashes, exit status, stdout and stderr. Each link policy produces the same classification. The second policy forces evaluation support on.

#gridtable(columns:(1fr,auto,auto,auto),[Ordinary cohort],[Same success],[Same failure],[Different],
[Early 13],[6],[3],[4],[Table repair 13],[9],[3],[1],[Additional 6 at audit],[1],[2],[3])
The residual original difference invokes shen.printF by name. The extra failures read an unset global directly through one or two helpers. The Linux x86-64 reconstruction and macOS arm64 replay agree byte for byte on the four original result files (76 records including six selected strict pairs) and the three extra JSON files. The strict executable sample contains Fibonacci, hello, symbolic substitution and three registry observers. All six pairs agree. The independent admission scan refused seven of the original thirteen and all six additions. Symbolic substitution is a separate control.

*Historical graph timing.* Twelve fresh processes on each of eight inputs gave 96 agreements among worklist, Warshall and rules. For Fibonacci, median run times were 0.138, 179.6 and 44.0 ms respectively. For runtime evaluation they were 4.202, 746.3 and 76.7 ms. Warshall computes all pairs in cubic time and quadratic space. These queries need one root set. The rules timing also includes fact extraction and other analyses.

*Launch timing.* The macOS series covers 2,280 fresh launches, 30 per configuration. Fibonacci medians of 3.829 ms full and 3.664 ms ordinary include startup. Groups for the identical full binary span 3.639–3.829 ms. That variation exceeds the apparent gain. No speedup follows. Full, ordinary and evaluator-forced ordinary executables measured 1,374,864, 607,096 and 895,464 bytes respectively.
#pagebreak()
= The economics of initialization
The full Fibonacci kernel contains 739 definitions and 339,680 bytes. Strict deletion removes 16 definitions and leaves 336,298 bytes. Following lexical references through recursive components removes 37. Boot alone already reaches the remaining 702. Both Fibonacci and symbolic substitution add the same three kernel roots, pr, shen.app and stoutput.

#block(fill:rgb("f3f6f5"),inset:10pt)[
*Figure 2. Graph calculations only* \
#text(size:9pt)[Substitute the indicated rows into a fixed full graph and repeat lexical closure. Bar length is retained kernel bytes relative to full.]
#let bar(n) = rect(width: n / 339680 * 100%, height: 8pt, fill: if n > 200000 { teal } else { rust })
#gridtable(columns:(auto,auto,auto,auto,auto,1fr),
[Boot],[Error],[Defs],[Bytes],[Saved],[],
[Full],[Full],[702],[329,861],[2.89%],bar(329861),
[Full],[Ordinary],[701],[329,614],[2.96%],bar(329614),
[Ordinary],[Full],[427],[164,098],[51.69%],bar(164098),
[Ordinary],[Ordinary],[413],[160,076],[52.87%],bar(160076))
These four calculations establish neither executable behavior nor permission to rewrite either row.]
Changing the handler alone saves 247 bytes. After changing boot it saves 4,022. Shared reachability makes the effects nonadditive. A signature action can consume many bytes yet point to code retained through other paths. Dropping signature edges alone leaves 702 rows. Reducing the initializer itself and shrinking its reachable set are separate objectives.

*Executed comparison.* The supplied Linux study built the full-boot lexical candidate separately. Both controls matched their references under both policies. Fibonacci executable bytes fell from 1,373,492 to 1,356,884 and symbolic from 1,373,708 to 1,357,100. The more aggressive ordinary Fibonacci kernel measured 19,535 bytes. Its 320,145-byte saving comprises 254,842 definition bytes, 65,128 initialization bytes and 175 bytes from rewriting failure handling. The smaller error path can change interactive behavior.

The audited release check compared a 43.7 image with a 43.9 embedded engine and failed at byte 180. A 43.7 external host restored agreement on the election example. That historical failure preceded POSIX testing. Appendix C separates current checks from the audit.
#pagebreak()
= Correctness and its limits
The experimental Shen equality checker accepted a false closed equation. Substituting free x for x_p under a binder x forced renaming. Choosing x_p exposed the new binder to the very substitution being applied. Abstracting the result yielded the first projection instead of the second. The repair excludes substitution keys as well as free names in the body and range. The two verdicts reverse on replay. An independent locally nameless oracle agrees on 780 typed substitutions. General substitution soundness remains open.

The earlier HOL4 stack theorem required a definition for every string outside a finite deletion list. A fresh string outside both finite tables refutes that premise. The repaired statement uses a finite list K. Boot and application roots belong to K, each member has a definition whose calls stay in K, and K excludes every deletion. Induction on fuel keeps each pending request in K. Lookup avoidance then follows from disjointness. K14 replay includes an init row, a self-calling loop and a deleted dead row. This proves an applicable prefix theorem for a direct-call machine. It leaves the correspondence to reflective execution open.

= Related work and future research
Agesen and Ungar [1] study extraction in Self, where selectors also challenge simple call edges. Yvon and Feeley [2] show how a compact Scheme system can retain interactive evaluation. CompCert [3] supplies a useful contrast in verified elimination of unused globals. Our experiment isolates the observable effects of registration even with every body retained.

The next experiment should first certify dead literal assignments, then signatures, lambda registrations, arity and exports, and finally macro registration. Keep failure behavior fixed. Compare distinct service demands before claiming application-specific reachability. The target remains at least 50% kernel reduction for each designated application, distinct justified kernels and all eighteen obligations. No current result meets that conjunction.

*Bibliography* \
#link("https://bibliography.selflanguage.org/_static/gold.pdf")[[1] O. Agesen and D. Ungar. Sifting Out the Gold. OOPSLA, 1994.] \
#link("https://doi.org/10.1145/3486606.3486783")[[2] S. Yvon and M. Feeley. A Small Scheme VM, Compiler and REPL in 4K. VMIL, 2021.] \
#link("https://compcert.org/doc/")[[3] CompCert. The CompCert verified compiler. Unusedglob and Unusedglobproof.]
#pagebreak()
#set heading(numbering:none)
= Appendix A · Practical manual
Use trusted source and fresh directories. From the project root run
```sh
go build -o ./yg .
./yg shake tests/fib.shen full --host builtin --no-shake
./yg shake tests/fib.shen slice --host builtin
./yg why tests/fib.shen --trace +
./yg shake --strict tests/fib.shen bundle
./yg verify bundle
./yg verify --hol4 bundle
```
Compare kernel-version and the ordered user files before interpreting a diff. Read needs-eval before linking. Inspect computed-names and init-order even when the CLI succeeds. A weak diagnostic calls for inspection of every possible helper path. For a refused strict request keep the diagnostic and stop. For an accepted one, verify the exact bundle, then compare both images under the intended driver. Keep host-specific boot effects in the comparison.

= Appendix B · Proof inventory
The deletion relation preserves lookups outside deleted keys. The trace theorem assumes avoidance. The stack theorem derives avoidance in its own machine. The boot theorem permits trimming literal writes under projected observation. The Shen equality experiment checks local proof steps. None proves the executable validator implies equality of all KLambda behaviors. See verification/ledger.md for T01–T18, including decoding, effects, divergence and implementation refinement.

= Appendix C · Experimental protocol
Use the immutable tree and instructions in research/README.md. Keep stock output separate from full versus slice. Build each pair with identical user bytes, run twice, then repeat with evaluation forced. Compare both streams including caught failures. Use separate output directories for historical and repaired runs. Treat strict rejection as a separate outcome. For launch measurements randomize fresh processes and group identical executable hashes. The Linux archive contains the graph experiment, measurements and source reconstruction report. Historical graph timings come from the supplied 43.9 working paper on JIT 0.23. The audited executable comparisons use 0.24.

#include "update.typ"
