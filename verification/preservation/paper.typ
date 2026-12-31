#set page(paper: "a4", margin: 23mm, numbering: "1")
#set text(size: 11pt)
#set heading(numbering: "1.")
#text(fill: rgb("#20685b"), weight: "bold")[RESEARCH DRAFT  /  SEMANTIC QUALIFICATION UNKNOWN]
#v(8pt)
#text(size: 23pt, weight: "bold")[Proof-Producing Extraction of KLambda Programs]

= The initialization problem
A deletion certificate compares ordered definitions. Changing a retained
initializer breaks that comparison even when no application calls a deleted
definition. We therefore separate initialization edits from deletion and
ask which observations distinguish the two boot stores.

#table(columns: (1.5fr, 1fr, 1fr), inset: 6pt,
  [*Kernel bytes*], [*Fibonacci*], [*Substitution*],
  [Original], [339,680], [339,680],
  [Edited initializer], [325,441], [325,658],
  [After 413 deletions], [152,609], [152,826],
  [Macro restored], [229,787], [230,004])

Restoring macro installation retains the procedure body and its syntactic
dependencies. Recomputing direct closure adds 156 definitions, including
the deleted recursive pair. Both results exceed the 169,840-byte bound.
The fallback still filters the lambda table.

= A restricted preservation theorem
Relate stores by equality of ordinary data and lookup agreement on each
observable property. Property zero denotes a lambda registration. A policy
selects observable lambda keys and separately permits registry inspection.
Installation stores code, arity and captured values. Invocation later checks
arity and transfers control to the saved code.

The proof proceeds by induction on ordered actions. For a shared write,
first-key replacement returns the new value at the selected slot and leaves
other queries unchanged, even under bucket collisions. A skipped installation
can change only a hidden slot. An admitted read therefore gives the same
answer. Explicit failure ends both runs at the same action. The remaining
case follows from the induction hypothesis on related successor stores.

The restriction matters. Inserting one hidden registration into an empty
bucket changes its length from zero to one. Likewise an empty macro registry
and a singleton registry disagree on emptiness. Neither raw observation can
be inferred from agreement on visible lookups.

#pagebreak()
= From stored procedures to execution
The instruction machine records a program counter, environment, store,
return stack and handler stack. A call through an observable property
resolves identical code and captured data, or the same lookup or arity
fault. An exchange receives a reply determined by prior events and the
request. Induction on fuel gives equal finite prefixes for every such reply
function, including silent steps and termination markers.

This argument assumes one instruction map with safe operations at every
address. It leaves open the interpretation of original KLambda expressions,
allocation effects, stack unwinding and the relation between different
definition maps. In particular, constructing a procedure as inert data
does not establish that omitting a host allocation is safe.

= Replay and evidence
The native checker derives edits from the original initializer. It compares
unchanged byte ranges, the replacement registry and every retained
registration, then checks an ordered deletion witness. Independent evaluation
in HOL4 checks a filter over numeric identifiers for exact action bytes.
The decoder and identifier assignment remain trusted.

The original 183 registrations cover 173 keys. The policies retain 32 and
35 rows respectively. The differing names arise in direct application syntax.
That observation does not establish which procedures must be present at
runtime. None of the repeated keys survives in these two policies. The
general ordered filter theorem also covers repeated retained keys.

= Limits of the result
Both experimental kernels retain a macro registry read in
`macroexpand`. Each has 15 computed calls without an operational
reachability proof. The conditional graph alone cannot exclude an indirect
observer through the printer, an error handler or a native callback.
The 31 observed primitive bindings require behavioral correspondence.

The next proof must establish the observation restriction from the actual
boot and application paths, or retain the affected registrations. The
reproduced 84 launches give empirical evidence for the frozen experiment.
They do not close these proof obligations.

#v(12pt)
#text(size: 9pt)[Reproduction and theorem inventory are in
`verification/preservation/README.md`. The accompanying ledger records
artifact hashes and call spans. This draft makes no release claim.]
