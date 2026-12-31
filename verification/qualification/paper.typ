#set page(paper: "us-letter", margin: 0.9in, numbering: "1")
#set text(size: 10.5pt)
#set par(leading: 0.64em)
#let ink = rgb("#153950")
#let accent = rgb("#08665e")
#show heading: set text(fill: ink)
#let data = json("measurements.json")
#let results = data.summary
#let label(body) = text(size: 9pt, fill: accent, weight: "bold", body)
#label[RESEARCH REPORT   /   30 DECEMBER 2026   /   KERNEL 43.9]
#v(10pt)
#text(size: 24pt, weight: "bold", fill: ink)[Proof-Producing Extraction of KLambda Programs]
#v(8pt)
#block(fill: rgb("#edf5f2"), inset: 11pt, width: 100%)[
  *Finding.* Two application-specific kernels fit half the original size.
  Both reproduce the observed output. Neither has a proof of equivalent
  behavior. Restoring one macro assignment brings back 156 definitions and
  exceeds the budget in both cases (preservation/ledger.json).
]
= Where the bytes went
The reference artifact contains 739 definitions and 397 initialization
actions. The experimental producer rewrites the macro registry and keeps
32 or 35 of 183 lambda registrations in order. This leaves all definition
names in place. A second pass deletes 413 definitions with a shared bitmap.
The earlier deletion-v1 audit alone retains 336,298 bytes. The gain therefore
depends on changing what happens before the application starts.

#table(columns: (1.6fr, 1fr, 1fr), align: (left, right, right), inset: 6pt,
  stroke: (x,y) => (bottom: 0.4pt + rgb("#b6c8d0")),
  table.header([*Kernel bytes*], [*Fibonacci*], [*Symbolic*]),
  [Original], [339,680], [339,680],
  [Edited initializer], [325,441], [325,658],
  [Ordered deletion], [152,609], [152,826],
  [Macro restored], [229,787], [230,004],
  [Half-size ceiling], [169,840], [169,840])
#text(size: 9pt)[Source — foundations/candidates.json and preservation/ledger.json.
The restored variant still omits registrations.]

= A distinguishing context
An application can read the registry and ask whether it is empty. The
original pair contains a callable and yields false. The replacement yields
true. Comparing only a successful printer trace would miss this distinction.
Likewise a retained dictionary lookup can agree even while the number of
physical entries changes. The theorem
`physical_count_counterexample` in preservation/preservationScript.sml
makes this latter failure explicit. A claim about all KLambda clients would
therefore be false. The question is whether the exact clients can observe
either change, including through their failure paths.

#pagebreak()
#label[02   /   PROOF BOUNDARIES]
= From source bytes to a statement
The two applications and the kernel are separate ordered byte sequences.
The foundation grammar records the original spelling of atoms and strings.
The new stack parser stores open groups and their children in reverse order.
It emits half-open spans, definition names, arities and entry positions.
The independent Python traversal agrees on those traces (ordered/check.py).
The HOL4 relations `ordered_unique`, `ordered_roundtrip`, `source_span`
and `kernel_rows_unique` extend the foundation decoder to ordered files,
slicing and duplicate-free definition rows. These generic results still
need concrete derivations over the original bytes, interpretation of numeric
atoms and correspondence with executable decoding.

= State and invocation
A live address map must preserve both sharing and distinction. In
heap/heapScript.sml, `related_mutation` uses injectivity on live addresses,
`fresh_allocation` extends the live set and `hidden_allocation` permits a
write outside it. Procedure captures remain opaque. Nothing here proves
which addresses a particular callback can observe.

The table model replaces the first matching binding. The final lookup is
the last registration for that key, or the previous binding when no
registration occurred. Filtering preserves retained lookups.
`filtered_resolve` also preserves fuel-bounded alias resolution when the
retained set is closed under aliases. The antecedent matters. An alias
from a retained key to an omitted key exposes the deletion.

= Reachability and recursive deletion
The lexical pass visits both branches, handler expressions, frozen bodies,
and the operator of a computed application. It records potential argument
sources and direct paths from initialization and application forms. A
syntactic path can cross a dormant closure. Its absence can miss a call
through an indirect target. Checking spans against the frozen ledger
reproduces 15 obligations per candidate. Neither dispatch to the vector
printer nor handler reentry can be dismissed on the evidence of one run.

The deleted mutually recursive pair `shen.<bterm>` and `shen.<bterms>`
illustrates why the optimizer's graph is insufficient. Both members return
when the registry is restored. The missing derivation must start from the
actual boot state, propagate callable origins through mutable tables and
prove every reachable lookup avoids deleted definitions. The conditional
67-definition boot graph in foundations/boot_paths.py does not supply it.

#pagebreak()
#label[03   /   OBSERVATIONS AND REPLAY]
= Interaction over time
Fix the same adaptive strategy for both runs. At each exchange it maps
history and request to a reply. In the abstract machine a configuration
and reply determine one step, with no scheduling or fairness assumption.
Execution has unbounded abstract resources. Terminal prefixes stop growing.
A silent infinite run continues to produce steps after its last visible
event, distinguishing it from termination.

Theorem `guarded_step` uses a predicate closed under every possible reply
on original states. It transfers the relation to the successor pair.
Induction gives `guarded_prefix` for every fuel and history. Function
extensionality gives `adaptive_behavior` for the whole prefix family,
so predicates on that family agree in either direction. The predicates
`forever`, `eventually_silent` and `infinite_io` illustrate the scope.
This argument still uses one abstract instruction map. It does not model
full KLambda unwinding or derive a relation between two different code maps.
The missing simulation must also preserve final values, exceptions and exit.

= A native structural certificate
The Shen producer derives the macro and registration edits from the original
kernel using an experimental key policy. A bitmap selects the surviving
definitions. The 750-byte certificate adds an application tag and fixed rule
references. The replay reconstructs the plan, checks the intermediate bytes
and consumes the entire bitmap while comparing ordered definitions.
A cross-application certificate fails even when the two bitmaps are identical.
The CLI bounds files and replay time, selects the expected input pins and
runs the checker on a private copy. See certificates/kernel.shen,
qualification/produce.shen and experimental.go.

The independent deletion audit starts at the edited intermediate. The
semantic effect of making that intermediate remains open. The current
trusted base includes Go admission, file handling, the Shen host, the HOL4
kernel and the respective adapters. Differential checks do not prove
executable refinement. A verifier must derive its conclusion from the exact
input bytes even when a witness is malicious. There is no semantic
acceptance rule in the experimental CLI.

= Relation to earlier work
The project's empirical study measured executable behavior. Its deletion
audit established conditional lookup preservation. This study separates
those results from the additional obligations created by editing initial
state. The earlier evidence remains independently replayable through the
four frozen inventories listed in the manual.

#pagebreak()
#label[04   /   EXPERIMENT]
= Paired bare-image launches
We rebuilt five variants of each application and shuffled trials within
each application using seed #data.seed. Every trial built a fresh image,
ran it twice and timed another launch including process startup. Values
below are medians and median absolute deviations in milliseconds across
#data.repeats timed launches per cell. Timing precision should not be
interpreted as evidence of a speedup.

#let timing(row) = [#calc.round(row.median_launch_seconds * 1000, digits: 2) ± #calc.round(row.mad_seconds * 1000, digits: 2)]
#table(columns: (1.4fr, 1fr, 1fr), align: (left,right,right), inset: 6pt,
 stroke: (x,y) => (bottom: 0.4pt + rgb("#b6c8d0")),
 table.header([*Variant*], [*Fibonacci*], [*Symbolic*]),
 ..(("full","Full"), ("ordinary","Ordinary"), ("v1","Deletion-v1"),
    ("reduced","Experimental"), ("fallback","Macro restored")).map(pair =>
     (pair.last(),timing(results.fib.at(pair.first())),timing(results.symbolic.at(pair.first())))).flatten())
#text(size: 9pt)[Source — measurements.json, #data.platform. The raw rows include
image size, definition count, registration count and build plus two-run time.]

All recorded trials returned zero with empty standard error. Fibonacci
printed `fib 20 = 6765` and symbolic substitution printed
`[blue green blue]`, each followed by a newline. The adapter installs
entry and initialization helpers. The 31 observed primitive name and arity
pairs have source pins in foundations/port.json. Their semantic contracts,
including stream failure and primitive callbacks, remain obligations.
The bare adapter and stock native overrides require separate correspondence
proofs. These timings do not measure a verified final image or isolate cold
startup, proof production or application computation.

= Reproduction and disposition
Follow qualification/README.md. Run `make preservation-clean` for isolated
replay and `make preservation-qualification` for the decision. The expected
decision is UNKNOWN for both applications. The ledger retains T01 through
T18 as open. Machine-code verification is deferred. No size threshold,
successful launch or structural replay changes that disposition.
