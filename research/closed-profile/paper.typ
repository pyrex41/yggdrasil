#set document(title: "Shen Programs Without Shen: Extraction That Refuses What It Cannot Justify")
#set page(paper: "us-letter", margin: (x: 25mm, y: 23mm), numbering: "1",
  header: text(size: 8pt, fill: rgb("116863"))[YGGDRASIL / CLOSED PROFILE #h(1fr) DRAFT FOR REVIEW · 2 JANUARY 2027])
#set text(size: 10.5pt)
#set par(leading: 0.68em, justify: false)
#set heading(numbering: "1.")
#let teal = rgb("116863")
#show heading: set text(fill: teal)
#show heading: set block(above: 1.3em, below: 0.7em)
#show raw.where(block: true): it => block(fill: luma(246), inset: 8pt, width: 100%, it)
#let gridtable(..args) = block(above: 1em, below: 1em, table(stroke: (x, y) => (bottom: 0.45pt + luma(190)), inset: (x: 5pt, y: 4.5pt), align: left, ..args))
#let claim(name, body) = block(fill: rgb("edf5f3"), inset: 9pt, width: 100%, above: 1em, below: 1em)[*#name.* #body]
#let argue(body) = block(above: 0.8em, below: 1em)[_Argument._ #body]

#text(size: 23pt, weight: "bold")[Shen Programs Without Shen] \
#text(size: 14pt)[Extraction that refuses what it cannot justify]

#block(fill: rgb("edf5f3"), inset: 11pt)[
*Abstract.* Yggdrasil extracts a standalone program from a Shen image by deleting what the program does not use. Shen is reflective, so "does not use" is hard to establish, and earlier versions sometimes changed a program's answer. We describe a separate mode, the _closed profile_, that handles a smaller language and refuses every program outside it. The central rule is that no function name may appear as a value. With no way to make a symbol at run time, every function a program can call is then named in its code, and a simple traversal finds them all. We state the conditions under which the extracted program behaves like the original, and prove in HOL4 that they suffice for a model of KLambda. HOL4 also checks the slices of all 22 accepted test programs against the theorem, and the built programs agree with the full kernel on two ports. The compiler, the ports and our checker remain unverified.]

= The problem

This program needs very little of Shen.

```shen
(define fib
  0 -> 0
  1 -> 1
  N -> (+ (fib (- N 1)) (fib (- N 2))))

(output "fib 20 = ~A~%" (fib 20))
```

It needs arithmetic, comparison and enough of the printer to show a number. It does not need the reader, the typechecker, Prolog or the macro expander. The kernel it is normally shipped with has 742 functions. Sixteen of them are enough.

Finding those sixteen looks easy: start from the functions the program calls, add the functions those call, and stop when nothing new appears. What makes it hard is that a Shen program can also reach a function by its name. It can build a symbol from a string and apply it. It can ask for the list of external functions, expand a macro, or evaluate code it has just read. A tool that deletes functions then has to predict what a running program might ask for.

Mark Tarver, who wrote the original Yggdrasil, has called it a "porcupine program" for this reason, and suggested starting again from pure Shen with a tool that says "Sorry, not my game" when a program is out of its reach [1]. This paper follows that advice. Its contribution is a definition of the game:

- a set of syntactic rules, applied to compiled code, that decide whether a program is accepted (Sections 2 and 3)
- a statement of what acceptance guarantees, with its assumptions and a machine-checked proof (Section 4)
- an implementation, with its cost and its test results (Sections 5 and 6).

Section 7 returns to the questions that prompted the work.

= What is accepted

The rules apply to KLambda, the small language to which Shen compiles, and not to Shen source. Patterns, macros and currying are gone by then. Shen's own compiler produces the KLambda. The same rules are applied to every kernel function the program pulls in, so the kernel gets no special trust.

An accepted program is a sequence of top-level forms. Each is a function definition, an assignment or an expression. Expressions are built from the following.

#gridtable(columns: (auto, 1fr),
  [*Form*], [*Condition*],
  [`if` `cond` `and` `or` `let` `lambda` `freeze` `trap-error`], [well formed; no variable has the name of a function],
  [`(f a b)`], [`f` is a function of the program, an allowed primitive or an accepted kernel function, called with exactly its number of arguments],
  [`(E a)`], [any expression may be applied to one value; KLambda is curried, so this covers every call of a computed function],
  [number, string, `()`, symbol], [the symbol is not the name of a function],
  [`(value g)` `(set g E)`], [`g` is written out, and the program assigns it at the top level before anything can read it])

The allowed primitives are arithmetic and comparison, equality, pairs, strings, `str`, errors, and byte input and output. They exclude `eval-kl`, `intern`, vectors, files and the clock.

Two rules concern order. Full Shen defines functions as it reaches them, so an expression must not be able to reach a function that is defined below it. In the same way it must not be able to read a global that is assigned below it. "Able to reach" is judged from the text, following calls through function bodies. It does not ask whether the call would happen.

Mutable state is allowed. A function may assign a global as often as it likes, provided the program has first assigned it at the top level. This accepts a memo table or a counter, and it means that no accepted program stops because a global has no value.

== What refusal looks like

A refusal lists every reason, names the place, and writes nothing. No option overrides it.

```
REFUSED pick: name-as-value: reverse -- write (fn reverse) if you mean the function
REFUSED start: not-assigned-at-top: *counter*
REFUSED top: kernel: eval (eval: primitive: eval-kl)
```

The last line says that the program calls the kernel function `eval`, and that `eval` is unacceptable because it uses `eval-kl`. Programs that use `eval`, `load`, `read`, `intern`, tuples, vectors, property lists or Prolog are all refused today. Some could be accepted later. Others, such as those that evaluate what the user types, should never be.

= Why a name is the danger

In full Shen a symbol in function position stands for the function it names. So this definition can call anything.

```shen
(define apply-to-one
  F -> (F 1))
```

An extractor cannot tell from this code what `F` will be. Forbidding the definition would forbid higher-order programming. The closed profile forbids something else: the symbol `reverse` may not be used as a value anywhere. A programmer who wants to pass the function writes `(fn reverse)`. The compiler turns that into `(lambda X (reverse X))`, in which `reverse` is an ordinary call.

Then `F` can be a closure, in which case the code it runs was written in the program or the kernel and has been checked. Or it can be something else, in which case applying it is an error, as it would be in full Shen. It cannot be a name. This needs the restriction on making symbols as well, because a program that could call `intern` could make the name it was not allowed to write.

The restriction has a useful consequence. _Every function the program can call is named, in call position, in code that has been checked._ The set of functions needed can be read from the text.

= What is guaranteed

== The two runs

We compare two runs of the same compiled program on the same port.

- The *full run* loads the whole kernel, initialises it, and evaluates the program's forms in order.
- The *slice run* starts with four constants: the two standard streams, `*hush*` as false, and the printer's limit of 20. It has the program's functions and a set $K$ of kernel functions. It evaluates the program's other forms in the same order, leaving out type signatures.

$K$ is the smallest set that contains every kernel function called in the program and every kernel function called in a member of $K$. Three functions in $K$ may be replaced by simpler ones, discussed below.

== Assumptions about the world

#gridtable(columns: (auto, 1fr),
  [*A1*], [*Same port.* A primitive gives the same result in both runs for the same arguments and the same input so far. The port evaluates arguments in the same order in both.],
  [*A2*], [*Known names.* The checker's list of function names includes every function the full system can find by name. This leaves out functions that a port or library adds to the kernel.],
  [*A3*], [*Quiet start.* Initialising the full kernel finishes, neither reads nor writes, and gives the four constants the values above.],
  [*A4*], [*Quiet signatures.* Evaluating an accepted type signature finishes, neither reads nor writes, and changes no function and no global that checked code can use.],
  [*A5*], [*Trusted build.* The compiler produced the KLambda that the source means, and the port turns KLambda into machine code correctly.])

== Conditions on the run

Three things can happen in an accepted program that the rules do not prevent. The guarantee covers runs in which they do not.

#gridtable(columns: (auto, 1fr),
  [*C1*], [*No failed match inside the kernel.* The full kernel's handler prints a prompt and reads a reply. For example `(map f 5)` does this. A failed match in the program's own functions is covered, because the compiler turns it into a plain error in both runs.],
  [*C2*], [*No printing or comparing of opaque values.* A procedure, stream or error object is never given to the printer, `str` or `=`. What a port does here varies. One of ours prints a memory address.],
  [*C3*], [*Enough memory and stack.*])

#claim("Theorem")[Let a program be accepted, and assume A1–A5. If its full run meets C1–C3, then the slice run consumes the same input and writes the same output. If one run finishes, so does the other. If one stops with an uncaught error, so does the other. If one runs forever, so does the other.]

== The argument

This is the proof in outline. Section 4.5 describes the HOL4 version.

Call a value _clean_ if it contains no symbol that names a function. In detail: numbers, strings, booleans, `()`, streams and error objects are clean; a symbol is clean if it is not a function's name; a pair is clean if both parts are; a closure is clean if its code is checked and the values it has captured are clean.

#claim("Lemma 1 (values stay clean)")[In either run, every value that checked code computes, binds or stores in a global is clean.]
#argue[By induction on the number of steps. A constant in checked code is clean, because the rules refuse a function's name there. A `lambda` or `freeze` in checked code makes a clean closure. Of the allowed primitives, `cons` builds a pair from clean values, `hd` and `tl` return part of one, and the rest return numbers, strings, booleans or an argument. None makes a symbol. A read of a global gives one of the four constants, which are clean, or a value stored by checked code. Calls and returns only move values. One call is exempt from the rule about names: a kernel function reports its own failure by passing its name to `shen.f-error`. C1 says the full run does not do this.]

#claim("Lemma 2 (calls stay inside)")[In either run, checked code calls only the program's functions, allowed primitives, members of $K$ and checked closures. The slice has all of them.]
#argue[A call `(f a b)` names its target, and $K$ was built to contain it. In a call `(E a)` the value of `E` is clean by Lemma 1. If it is a closure, its code is checked. If it is a symbol, it names no function by A2, so the call is an error in both runs. Anything else is an error in both runs. The program may not redefine a kernel function, so a name means the same function in both.]

#claim("Lemma 3 (order does not matter to the slice)")[When either run evaluates a top-level expression, every function it can reach has been defined and every global it can read has been assigned.]
#argue[The order rule follows the names in the expression through the bodies of the program's functions, and refuses the program if it meets a function or global that comes later. A closure stored by an earlier expression contains only code from that expression or from functions it could reach, which were examined then. So a port may install all the program's functions before running anything, as some do, and no run can observe it.]

#claim("Lemma 4 (replacements)")[Under C1 and C2, the three replaced kernel functions give the same results as the originals.]
#argue[`shen.f-error` is not called, by C1. The original `shen.arg->str` tests for a vector, and the replacement does not. No clean value is a vector, so the test always fails. The original `shen.atom->str` invents a name if `str` fails. By C2 it is given only a number, symbol or boolean, for which `str` succeeds. Printing a list calls these functions on its parts. Values are finite and pairs cannot be changed, so an induction on the size of the value completes the case. Both versions finish and neither reads or writes.]

#claim("Proof of the theorem")[Relate a state of the full run to a state of the slice run when they are at the same point in the same code, with the same local values, the same pending work, the same values in the program's globals and the four constants, and the same input and output so far. The full run's other globals and functions are ignored.]

The initial states are related by A3. A definition changes nothing that matters, by Lemma 3, and a signature changes nothing that matters, by A4. Now take any step of checked code. By Lemma 2 both runs find the same function, or both fail. By A1 a primitive gives both the same result and the same input and output. Checked code reads and writes only the program's globals and the four constants, and the program may not assign a global that the kernel uses, so the ignored part of the full run's state cannot affect the step. A call of a replaced function takes a different but finite number of steps and ends in related states, by Lemma 4. So each run can always follow the other. If one stops, the other stops in the same way with the same output. If one never stops, neither does the other. #h(1fr) $square$

== The HOL4 proof

The proof in `verification/closed` is checked by HOL4 [6]. It defines KLambda by an evaluator with a bound on nested calls, and shows that the full run and the slice run give the same result at every bound. That covers runs that never finish. The evaluator has a separate outcome for code that needs a missing function, variable or global, and the theorem says that neither run ever reaches it.

The port is left open. The theorem holds for any primitives that satisfy three conditions, which restate A1 and C2. So that these are known to be satisfiable, the proof includes a small concrete port that meets them, and runs two of the compiled test programs on it. They print what they should.

The rules are also written as a function that HOL4 can execute, and proved to imply the theorem's hypotheses. We ran it on the slices of all 22 accepted programs, next to the unmodified kernel definitions, and HOL4 derived the theorem for each. Six deliberately broken programs or slices are refused. No step is assumed without proof.

== What this does and does not establish

The theorem is about a model. It takes A1--A5 and C1--C3 as given, and it relies on a small Python translator from KLambda to HOL4. A3 and A4 are statements about kernel code that could be proved and have only been tested. The checker that users run is written in Shen and is not verified. For the 22 programs this matters less, because HOL4 checked their slices independently.

The proof found one discrepancy. Two of our replacement kernel functions used different parameter names from the originals, which is harmless but not the exact match the theorem asks for. Writing out the argument had earlier exposed an error in the specification. It described the tracking prompt as something that only happens when source is loaded, when a failure inside `map` also causes it in a compiled program.

= The checker and its cost

The rules are written in Shen, in 386 lines including comments. They compile to KLambda that uses only primitives and `hash`, so the checker does not itself need a Shen image. A Go program supplies the kernel's text and writes the result.

Selecting $K$ visits each needed function once. Each name is looked up in a hashed table, so the expected work is proportional to the size of the program plus the size of the functions kept. Two parts are not linear: a local variable is found by searching the enclosing variables, and the functions visited so far are kept in a list. The first depends on how deeply the code is nested, and the second is bounded by the size of the kernel.

#gridtable(columns: (1fr, auto, auto, auto, auto, auto),
  [*Functions in the program*], [10], [100], [1,000], [2,000], [4,000],
  [*Time to check*], [0.07 s], [0.08 s], [0.18 s], [0.26 s], [0.53 s])

Times are medians of 15 runs on a shared 2.1 GHz Xeon, for a generated chain of small functions. They include starting the tool and compiling the program. Most of the time for small programs is start-up. Most of it for large ones is Shen's compiler.

== Does Warshall's algorithm help?

Warshall's algorithm finds every pair of functions in which the first can reach the second. We need only what can be reached from one starting set. For kernel 43.9, a graph of 742 functions and 3,229 edges, we timed the graph step alone in Go.

#gridtable(columns: (1fr, auto, auto),
  [*Method*], [*Time*], [*Answers produced*],
  [Worklist from the calls in `fib`], [0.0005 ms], [the 16 functions needed],
  [Warshall, one byte per pair], [17 ms], [35,455 reachable pairs],
  [Warshall, packed into machine words], [1.4 ms], [35,455 reachable pairs])

Warshall is affordable at this size, but it does thousands of times more work to produce answers that are then thrown away. It could help a tool that asked about many starting points in one fixed graph.

Keeping more of Shen's reflection would not change this. When names are data, some edges exist only if something else is reachable: if `eval` can be reached, so can any function whose name the program can build. A worklist can add such edges as it finds them. Warshall's algorithm needs the whole graph first. The hard question is then which edges exist, and no closure algorithm answers it.

= Evidence

*Verdicts.* The repository had 28 test programs before this work, many written to break extraction. Eight are accepted and 20 refused. A further 38 were written for the profile: 14 that must be accepted, and 24 that must each be refused for a stated reason.

*Behaviour.* Each of the 22 accepted programs was built four ways, as a slice and with the full kernel, on shen-go 1.9.0 and on Shen/JIT 0.24. Stock Shen/JIT also loaded each source file directly, which tests assumption A5 as well. Output and success or failure agreed in every case. They were compared after removing the tracking prompt that stock Shen prints for a failed match. All of this was on Linux x86-64. No Common Lisp port has been tried.

*Size.*

#gridtable(columns: (1fr, auto, auto, auto, auto, auto),
  [*Program*], [*Kernel text*], [*JIT slice*], [*JIT full*], [*Go slice*], [*Go full*],
  [`hello`], [634 B], [398 KB], [1,373 KB], [3.74 MB], [7.66 MB],
  [`fib`], [1,853 B], [402 KB], [1,373 KB], [3.76 MB], [7.67 MB],
  [`stdin-sum`], [2,140 B], [404 KB], [1,374 KB], [3.78 MB], [7.68 MB],
  [`parity`], [3,982 B], [411 KB], [1,376 KB], [3.80 MB], [7.65 MB])

The ordinary shake keeps about 19,500 bytes of kernel for `fib`. We make no claim about running speed, which was not measured carefully.

*Mistakes found.* Testing mattered more than we expected. The first version of the checker accepted four kinds of program that full Shen rejects: a type signature written as a call, a call before the function's definition, a function with a reserved name, and a macro used before its definition. All four came to light by loading the original source in stock Shen. Comparing two slices of the same compiled code could not have found them.

= The questions that prompted this

#gridtable(columns: (1fr, 1.55fr),
  [*Question*], [*Answer for the closed profile*],
  [How do you choose the right order of assignments from a factorial number?], [You do not. Source order is kept, and a program that depends on a later definition or assignment is refused.],
  [Is there a correctness proof?], [Yes, in HOL4, for a model of KLambda. The compiler, the port and the Shen checker are not verified.],
  [How is a port's own setup, such as the Common Lisp readtable, separated out?], [It is not extracted. It belongs to the port, which supplies it unchanged, and it falls under A5.],
  [What about macros at run time?], [Macros run only at build time and come first in the file. A program that needs them while running calls a function that is refused.],
  [Are there programs it should give up on?], [Yes, and it does so with reasons. It never produces a doubtful result with a warning.],
  [Is it documented and tested, with time measurements?], [Sections 5 and 6, and the specification in `docs/closed-profile.md`.],
  [Does Warshall help?], [No. Only one starting set is ever asked about.])

= Related and future work

Agesen and Ungar extracted applications from Self, where a message can also select its target by name, and used type inference to bound the possibilities [2]. We avoid the analysis by restricting the language. Yvon and Feeley fit a Scheme system with its evaluator into 4 KB [3], which is the better approach for programs that need to evaluate. CompCert removes unused globals with a machine-checked proof of preservation [4], and is the standard this work should be held to. An earlier Yggdrasil paper studies the harder problem of reflective programs [5].

Two gaps remain in the proof. The Shen checker could be verified, or made to emit the evidence that HOL4 now checks for the test programs. The assumptions about the kernel's initialiser and type signatures could be proved from their code. After that, tuples and programs in several files would widen what is accepted. Each should come with its own rule and its own case in the proof.

#set heading(numbering: none)
= References
#set par(hanging-indent: 1.4em, spacing: 0.7em)
[1] M. Tarver. _The Future of Shen_, September 2026, and a reply on Yggdrasil, 29 December 2026. Shen discussion group.

[2] O. Agesen and D. Ungar. Sifting Out the Gold. OOPSLA, 1994.

[3] S. Yvon and M. Feeley. A Small Scheme VM, Compiler and REPL in 4K. VMIL, 2021.

[4] CompCert. `Unusedglob` and `Unusedglobproof`. https:\//compcert.org/doc/

[5] _What Can a Shen Program See? Tree Shaking in a Reflective Programming Language._ Yggdrasil research draft, December 2026.

[6] The HOL4 theorem prover, Kananaskis-14. https:\//hol-theorem-prover.org
#set par(hanging-indent: 0pt, spacing: 1.2em)

= Appendix: how to use it and how to repeat the results

```sh
go build -o yggdrasil .
./yggdrasil check --closed tests/fib.shen         # verdict only
./yggdrasil shake --closed tests/fib.shen out/    # verdict and slice
go test -run TestClosed .                         # rules and fixtures
```

The command exits with 0 if the program is accepted, 1 if it is refused, and 2 if it does not compile and so has no verdict. A port's builder compiles the output directory as it would any other Yggdrasil slice. The two-port comparison is `scripts/closed-ports.py`, which lists what it needs at the top. The proof is replayed by `verification/closed/check.sh`. The rules are in `checker/closed.shen`, and the three replaced functions are in `checker/closed-runtime.kl`.
