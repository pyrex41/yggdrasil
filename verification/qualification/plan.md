# Yggdrasil — Complete proof-producing extraction

## 1. Objective and current position

Complete M7–M11 and all applicable T01–T18 obligations for the original Fibonacci and symbolic substitution applications. Establish that the executable Shen checker accepts application-specific reductions whose observable behavior is preserved throughout initialization and execution.

The existing work provides a useful foundation. I verified the current revision, all eleven entries in the preservation checksum inventory, the existing theorem structure and the outstanding dispatch ledger.

**The central research question remains whether the existing 55% reductions are semantically justified.**

| Measurement | Fibonacci | Symbolic |
|---|---:|---:|
| Original kernel | 339,680 | 339,680 |
| Edited intermediate | 325,441 | 325,658 |
| Experimental candidate | 152,609 | 152,826 |
| Reduction | 55.073% | 55.009% |
| Macro-restored fallback | 229,787 | 230,004 |
| Required maximum | 169,840 | 169,840 |
| Retained lambda registrations | 32 | 35 |
| Unresolved dynamic calls | 15 | 15 |
| Semantic qualification | UNKNOWN | UNKNOWN |

Restoring the macro registry currently reintroduces 156 definitions, including the original deleted recursive pair. Resolving macro observability is therefore a prerequisite for both the semantic and engineering objectives.

### Final theorem

For an independently established execution profile `E`, exact original artifact `B`, reduced artifact `R` and inert certificate `W`, establish:

```text
WellFormed(E, B)
∧ ExecutableAccept(E, B, R, W)
⇒
∀ input strategy.
  Permitted(E, input, strategy)
  ⇒ Behaviors(E, B, input, strategy)
     = Behaviors(E, R, input, strategy)
```

Behavior includes initialization, ordered external requests and responses, normal results, observable state, output, exceptions, handlers, exit status, termination, infinite interaction and silent divergence.

Both executions use the same adaptive environment strategy. Explicitly identify nondeterminism, fairness and resource assumptions. Abstract execution may assume unbounded resources. Certificate checking must have bounded resource consumption and refuse on exhaustion.

### Decisions carried forward

- Shen remains the implementation and native proof-replay language.
- HOL4 K14 remains the independent formal audit.
- The full portable KLambda export is the semantic reference.
- Bare Shen/JIT 0.24 and stock native overrides receive separate correspondence judgments.
- Preserve ordinary extraction and deletion-v1 compatibility.
- Keep deletion-v2 experimental until its executable acceptance theorem is established.
- Preserve signatures, exports, arities and original error handling.
- Suspend further size optimization until existing transformations have been investigated.
- Preserve the empirical paper and all four existing evidence inventories.
- Machine-code verification remains deferred.
- No external publication, push or release.

---

## 2. Proof architecture

```mermaid
flowchart TD
    A[Exact original artifact]
    B[Independent byte decoding]
    C[Operational KLambda semantics]
    D[Reachable-state invariant]
    E[Metadata observation restrictions]
    F[Macro and lambda preservation]
    G[Ordered definition deletion]
    H[Two-way application simulation]
    I[Complete observable behavior]
    J[Shen proof producer]
    K[Native executable replay]
    L[Independent HOL4 audit]
    M[Exact-snapshot qualification]

    A --> B
    B --> C
    C --> D
    D --> E
    E --> F
    D --> G
    F --> H
    G --> H
    H --> I

    B --> J
    F --> J
    G --> J
    J --> K
    I --> K
    I --> L
    K --> M
    L --> M

    style D fill:#ffe4b5,color:#222
    style E fill:#ffe4b5,color:#222
    style H fill:#dae8fc,color:#222
    style M fill:#d5efd5,color:#222
```

Maintain three separate judgments throughout:

| Judgment | Meaning |
|---|---|
| Structural acceptance | The proposed artifacts contain precisely the permitted ordered edits |
| Semantic preservation | The transformations preserve all admitted observations |
| Executable refinement | Successful execution of the actual checker implies the formal acceptance judgment |

The existing preservation directory supplies parts of the first two judgments. Neither its structural replay nor its abstract machine theorem establishes the third.

### Shared semantic interfaces

Define the interfaces before extending individual proof families.

| Type | Responsibility |
|---|---|
| `ExecutionProfile` | Grammar, evaluation policy, primitives, native overrides, external interactions and resource assumptions |
| `Artifact` | Immutable ordered files, exact bytes and entry points |
| `Program` | Decoded definitions, initialization expressions and application forms |
| `Value` | Numbers, symbols, strings, pairs, vectors, closures, procedures, streams and errors |
| `MachineState` | Expression, environment, store, heap, continuations, handlers, deferred callbacks and interaction history |
| `Observation` | Visible interaction, result, failure, exit or divergence |
| `StateRelation` | Correspondence between original and transformed reachable states |
| `ReachabilityCertificate` | Inductive invariant and checked transfer evidence |
| `TransformationCertificate` | Ordered edit witnesses and their preservation derivations |
| `AcceptanceTheorem` | Locally reconstructed proposition and explicit dependencies |

Use corresponding Shen and HOL4 definitions. Document every representation difference and establish its correspondence.

---

## 3. M7 — Complete initialization semantics

**Primary obligations:** T01–T04, T08, T10.

**Goal:** Connect the existing abstract boot-state theorems to the actual decoded KLambda initializer.

### M7.1 — Freeze and reproduce the starting point

Create an isolated workspace containing the complete current working tree, including untracked verification sources.

Record:

- Git revision and tracked changes.
- Complete source inventory and artifact hashes.
- Prepared JIT source and executable identities.
- HOL4 K14, Go, Python and Typst versions.
- Baseline checks, elapsed time and peak memory.
- Existing theorem conclusions and assumptions.
- All current UNKNOWN and DEFERRED judgments.

Verify the prior 592 files and the twelve added preservation files. Preserve the current evidence as an immutable milestone snapshot.

Use a jj workspace where practical. Ensure that untracked research material is included explicitly.

### M7.2 — Formal ordered artifact decoding

Replace trusted translation shortcuts with a formal decoding relation covering the grammar actually used by both artifacts.

Implement and prove:

- Exact ordered file decoding.
- Canonical atom, number and string representation.
- Byte offsets and half-open spans.
- Nested expression and application decoding.
- Definition names, arities, formal parameters and bodies.
- Initializer ordering and application entry ordering.
- Duplicate-definition refusal.
- Decoder determinism and complete input consumption.
- Accepted-byte round trips.
- Agreement between decoded byte spans and source terms.

Account for all 739 kernel definitions and all 397 initialization actions.

Build an independent Shen decoder and HOL4 decoding specification. Retain the Python decoder as a differential-testing oracle.

The formal statements for the original artifacts must be derived from their actual bytes. Eliminate reliance on a trusted numeric interning pass for the final acceptance theorem.

**Exit gate:** Both independent decoders establish the same ordered programs from the original bytes and refuse malformed, substituted, truncated and ambiguously decoded artifacts.

### M7.3 — Extend the state relation

Generalize the current `boot_state_rel` beyond a single property vector and identical addresses.

| Component | Required relation |
|---|---|
| Lexical environments | Related bindings and captured values |
| Ordinary globals | Related observable values |
| Heap | Partial correspondence preserving reachable identity |
| Property vectors | Related contents, aliases, allocation and mutation |
| Signature table | Exact preserved registrations |
| Exports | Exact contents and order |
| Arity table | Exact contents |
| Lambda registrations | Agreement on every reachable observation |
| Macro registry | Differences justified by observation restrictions |
| Streams | Corresponding visible requests and responses |
| Handler stack | Related handlers and unwind destinations |
| Continuations | Corresponding pending computations |
| Deferred callbacks | Related callable behavior and captured environments |

Model the heap correspondence as an extensible partial bijection. Permit unmatched allocations only when their separation from reachable observation is proved.

Distinguish:

1. Constructing a closure.
2. Storing a closure.
3. Retrieving a closure.
4. Invoking a closure.
5. Exposing its identity or representation.

Prove that skipping a closure allocation cannot affect admitted behavior through identity, aliasing, allocation order or observable native state.

### M7.4 — Prove ordered initialization preservation

Develop the correspondence between decoded initializer expressions and the existing ordered-action model.

Required theorem families:

```text
decode_initializer_sound
initializer_actions_complete
initializer_step_correspondence
related_global_update
related_heap_allocation
related_property_alias_update
related_closure_capture
related_handler_installation
related_stream_interaction
initializer_failure_correspondence
ordered_initialization_preserved
```

Establish the relation from the original initial state. Use transition induction to cover each supported action.

For unsupported actions, generate an explicit refusal containing the source span and missing semantic obligation.

The proof must derive preservation through the remaining initialization sequence. A continuation premise asserting the complete desired result is insufficient.

### M7.5 — Macro registration elimination

Analyze the original assignment:

```lisp
(set *macros*
  (cons
    (cons shen.macros
      (lambda X (shen.macros X)))
    ()))
```

and its proposed replacement:

```lisp
(set *macros* ())
```

Construct a complete macro-observation inventory covering:

- Direct global reads and writes.
- Computed symbol construction.
- Property aliases and escaping values.
- Calls to `macroexpand`.
- Runtime evaluation and loading.
- Printer and exception paths.
- Deferred closures.
- Native callbacks and metadata inspection.

Separate macro expansion performed before the application artifact is produced from expansion performed during admitted runtime execution.

Prove the following chain:

```text
Original artifact roots
⇒ Reachable states
⇒ Complete macro observation inventory
⇒ Omitted registration is unobservable
⇒ Related initialization results
```

Develop:

```text
macro_registry_reads_complete
macro_registry_aliases_confined
macro_closure_creation_pure
runtime_macro_expansion_excluded
macro_registry_noninterference
macro_assignment_preserved
```

The existing literal occurrence inventory is an initial diagnostic. Reachability must account for computed access and indirect observation.

**Fallback policy:** If an observation cannot be excluded, preserve the necessary original registration and remeasure the resulting candidate. Record the size failure and continue investigating which dependencies require retention.

### M7.6 — Lambda-table preservation

Model the actual ordered sequence of 183 registrations for 173 distinct keys.

Extend the existing dictionary results to include:

- First-key insertion and replacement.
- Duplicate registrations.
- Hash collisions.
- Mutable property-vector aliases.
- Counts and enumeration order.
- Closure allocation and captured environments.
- Native registration access.
- Delayed invocation.
- Failure on missing and malformed registrations.

Independently derive retained-key requirements from operational use.

| Registration group | Fibonacci | Symbolic |
|---|---|---|
| `+`, `-`, `cn` | Investigate retention | Investigate omission |
| `and`, `cons`, `cons?`, `hd`, `simple-error`, `tl` | Investigate omission | Investigate retention |
| Remaining shared keys | Derive from reachable execution | Derive from reachable execution |

The current shared-key list and direct application heads remain experimental policy inputs until these requirements are established.

Prove:

```text
ordered_registration_semantics
retained_registration_occurrences
registration_lookup_equivalence
unrelated_property_preservation
registration_alias_preservation
registration_callable_equivalence
hidden_registration_noninterference
observable_iteration_equivalence
```

Use the existing physical-count counterexample to enforce the distinction between observable lookup equivalence and unrestricted dictionary equality.

Retain every occurrence of each required key in original order.

**M7 completion gate:** Establish a checked, source-derived initialization theorem covering genuine differences between the two stores. Record any remaining application-dependent safety obligations explicitly for M8. Preserve the existing abstract results as reusable lemmas.

---

## 4. M8 — Operational reachability and computed dispatch

**Primary obligations:** T04–T08, T10.

**Goal:** Derive the observation restrictions and lookup-avoidance properties from actual reachable computations.

### M8.1 — Operational KLambda machine

Extend the current instruction machine to execute decoded KLambda expressions.

Implement:

- Literal and variable evaluation.
- Lexical environments.
- `let`, `do`, `if`, `cond`, Boolean short-circuiting.
- Direct application.
- Computed application.
- Partial and curried application where supported.
- Lambda and freeze construction.
- Thaw and deferred invocation.
- Recursive function calls.
- Global reads and writes.
- Heap and property-vector operations.
- `trap-error`, handler invocation and full unwinding.
- Primitive and external operations.
- Normal return and uncaught failure.

Use explicit evaluation contexts or continuation frames to capture the port's evaluation order.

Define a small-step transition system with visible interaction labels and silent transitions. Retain the existing instruction model as a derived machine only after proving its correspondence to the expression semantics.

Unsupported constructs must be unreachable by proof or cause refusal.

### M8.2 — Reachable-state invariant

Build a proof-producing abstract interpreter in Shen.

Use finite abstract domains for:

- Numeric ranges and representation.
- Symbol sets.
- String and list shapes.
- Vector tags and sizes.
- Property-vector identities.
- Callable origins and arities.
- Closure environments.
- Exception-handler destinations.
- Deferred callbacks.
- Global initialization phases.

Construct a monotone worklist analysis over program points and calling contexts. Use finite summaries for recursive components and conservative widening when required.

Produce a certificate containing the proposed invariant and transfer facts. The independent checker verifies:

1. The original initial state satisfies the invariant.
2. Every reachable transition preserves it or yields a permitted terminal behavior.
3. Every dynamic target is covered.
4. Every assumed exclusion follows from the invariant.
5. Every reachable lookup resolves to an admitted definition or primitive.

An analysis timeout, unresolved value or excessive abstract state becomes UNKNOWN.

Prove:

```text
initial_state_admitted
abstract_transfer_sound
reachable_state_invariant
reachable_call_targets_complete
reachable_lookup_avoids_deleted
reachable_metadata_observations_complete
```

The optimizer's reachability graph may suggest invariants. It cannot establish their validity.

### M8.3 — Discharge all conditional boot premises

Revisit the current 67-definition conditional boot graph.

| Premise | Required proof |
|---|---|
| Deferred initializer lambdas | Closure creation leaves bodies dormant, and every later invocation is covered |
| Vector printer branch | Reachable values satisfy the necessary representation predicate |
| `shen.set-lambda-form-entry` | Every reachable argument has the expected registration shape |
| `shen.assoc-set` | Reachable bucket and pair structures satisfy the access invariant |
| `shen.map-h` | List and callback contracts hold throughout recursion |
| `shen.prodbutzero` | Numeric and structural preconditions hold throughout recursion |
| Hash callback | Every reachable callback resolves to the modeled byte conversion |
| Handler reentry | Unwinding and callback execution preserve the invariant |

For each premise, produce a named theorem with explicit antecedents and an exact source binding.

Allow the reachable graph to grow when the proof discovers additional dependencies. Recompute the retained set after every such change.

### M8.4 — Resolve all computed calls

The current ledger identifies the following 15 dynamic call sites in each candidate.

| Definition | Sites | Proof strategy |
|---|---:|---|
| `compile` | 1 | Establish parser callback origin or exclude runtime compilation |
| `fn` | 1 | Resolve registered procedures, nullary calls and error paths |
| `shen.custom-pattern-compiler` | 2 | Resolve procedure retrieval and curried result |
| `shen.custom-pattern-reducer` | 1 | Bound reducer origins |
| `shen.for-each` | 1 | Propagate higher-order callback contracts |
| `shen.map-h` | 1 | Establish the complete reachable callback set |
| `shen.read-loop` | 1 | Prove reader reachability or exclusion |
| `shen.source-form-expansion` | 1 | Resolve stored source procedures |
| `shen.source-macro-walk` | 2 | Establish runtime macro expansion behavior |
| `shen.vector->str` | 1 | Resolve vector-tag dispatch or exclude the branch |
| `shen.walk` | 2 | Bound traversal callbacks |
| `thaw` | 1 | Establish deferred procedure origins and arity |
| **Total** | **15** | |

Expand the ledger for each application with:

- Artifact digest and byte span.
- Source definition and expression.
- Reachable calling contexts.
- Callable origin and captured environment.
- Possible targets and exact arities.
- Registration dependency.
- Successful and exceptional behavior.
- Invariant and theorem dependencies.
- Final disposition.

Allowed dispositions:

| Disposition | Required evidence |
|---|---|
| RESOLVED | One exact callable and arity proved |
| BOUNDED | Complete finite target set and arities proved |
| UNREACHABLE | Operational invariant excludes execution |
| UNKNOWN | Qualification refused |

A different candidate may introduce additional sites. Regenerate the ledger from the actual artifact for every candidate.

### M8.5 — Recursive deletion

Establish the complete direct and indirect call relation, including calls originating from:

- Initialization.
- Application expressions.
- Closure creation and delayed execution.
- Property and lambda-table retrieval.
- Error handlers.
- Primitive callbacks.
- Printer dispatch.
- Native entry points.

Compute strongly connected components and prove that the retained closure is closed under all reachable lookup transitions.

Explicitly investigate the existing deleted pair:

```text
shen.<bterm> ↔ shen.<bterms>
```

Demonstrate that at least one genuinely recursive component is unreachable in every qualified candidate.

**M8 completion gate:** No unresolved reachable dispatch site, no assumed deleted-lookup avoidance, and a source-derived proof of all observation restrictions required by M7.

---

## 5. M9 — Primitive correspondence and application preservation

**Primary obligations:** T09–T15.

**Goal:** Establish complete observable behavior equivalence for both original applications.

### M9.1 — Primitive and port contracts

Complete the contracts for the 31 observed primitive name/arity pairs.

| Family | Operations |
|---|---|
| Arithmetic | `+`, `-`, `*` |
| Comparisons | `<`, `<=`, `>`, `>=`, `=` |
| Predicates | `number?`, `string?`, `cons?`, `absvector?` |
| Lists | `cons`, `hd`, `tl` |
| Strings | `cn`, `pos`, `tlstr`, `string->n`, `n->string` |
| Symbols | `intern`, `str` |
| Globals | `set`, `value` |
| Vectors | `absvector`, `<-address`, `address->` |
| Streams | `char-stream?`, `write-byte`, `write-string` |
| Errors | `simple-error` |

For every primitive, establish:

- Accepted argument representations.
- Return relation.
- Heap allocation and mutation.
- Global effects.
- Aliasing and identity.
- Exceptional behavior.
- Callback possibilities.
- Stream interactions.
- Termination or divergence conditions.
- Correspondence with the pinned implementation.

Check inventory completeness again after operational reachability is established.

Maintain three separate correspondence columns:

| Layer | Qualification |
|---|---|
| Portable KLambda | Formal reference semantics |
| Bare Shen/JIT 0.24 | Pinned implementation correspondence or named environmental premise |
| Stock host | Independent override inventory and correspondence |

Any unverified implementation premise must appear in the final theorem and report. An assumption cannot assert the transformation's safety, unreachable observations or equivalent application behavior.

### M9.2 — Original printer preservation

Remove reliance on the instrumented printer from the production proof path.

Use the existing formatting and output theorems to establish:

- Original `shen.app` execution.
- Original `shen.arg->str` branch selection.
- Number rendering.
- Symbol conversion.
- List and compound rendering.
- Vector handling.
- `gensym` and exception-handler reentry.
- Character-stream and byte-stream selection.
- Output ordering and responses.
- Partial writes, refusal, blocking and failures.

Relate the diagnostic printer to the original printer separately, retaining the diagnostic artifact solely for testing.

Prove the complete printing path from the original application expressions to the external interaction semantics.

### M9.3 — Fibonacci application

Use the exact original application bytes.

Establish:

- Initial application bindings and entry expression.
- Correct recursive call resolution.
- Numeric representation invariants.
- Arithmetic and equality contracts.
- Recursion termination for the supplied input.
- Returned Fibonacci value.
- Construction of the original output string.
- Original printer execution.
- External requests and possible responses.
- Final result, failure and exit behavior.

Derive every required registration and dynamic lookup from the operational execution.

Preserve the actual application input and program. Do not substitute a simplified Fibonacci implementation.

### M9.4 — Symbolic substitution application

Use the exact original substitution bytes.

Establish:

- Symbol identity and comparison.
- Input list construction.
- Recursive traversal.
- Structural termination.
- Correct replacement of matching symbols.
- Preservation of the remaining structure.
- Reachability of the partial-function error branch.
- Original rendering and output behavior.
- Final result, failure and exit behavior.

Prove why the symbolic application admits a different registration policy from Fibonacci.

### M9.5 — Two-way simulation

Generalize the existing same-instruction-map lockstep theorem to distinct original and reduced programs.

Define a relation over paired machine states that combines:

- Corresponding source expressions.
- Related environments and heaps.
- Related pending computations.
- Preserved metadata observations.
- Matched externally visible effects.
- Related reachable definitions.
- Related handlers and callbacks.

Support finite silent steps when initialization edits alter execution length.

Establish a well-founded progress argument for unmatched silent steps. Prevent an infinite original computation from being hidden by finite transformed execution or vice versa.

Required theorem families:

```text
full_to_intermediate_simulation
intermediate_to_full_simulation
intermediate_to_reduced_simulation
reduced_to_intermediate_simulation
silent_progress
adaptive_environment_correspondence
normal_result_preserved
exception_behavior_preserved
exit_status_preserved
infinite_interaction_preserved
silent_divergence_preserved
maximal_behavior_equivalence
```

Prove preservation for every permitted adaptive environment strategy, including strategies that change responses according to prior requests.

### M9.6 — Compose the application theorem

Construct the final semantic proof:

```mermaid
flowchart LR
    A[Original full kernel]
    B[Macro-preserved kernel]
    C[Lambda-preserved intermediate]
    D[Reduced kernel]
    E[Equivalent maximal behavior]

    A -->|Macro theorem| B
    B -->|Registration theorem| C
    C -->|Deletion theorem| D
    D -->|Application simulation| E
```

Each transformation must have its own exact predecessor, successor and preservation theorem.

Ensure the composition retains all dependencies and port assumptions.

**M9 completion gate:** HOL4 K14 establishes full-to-reduced semantic preservation for both exact applications under explicitly declared environmental premises. All T04–T15 semantic obligations are discharged for the admitted reference profile.

---

## 6. M10 — Shen-native proof production and executable acceptance

**Primary obligations:** T01–T03, T16–T18.

**Goal:** Make the preservation argument independently replayable by the actual Shen checker.

### M10.1 — Certificate format

Introduce a versioned, inert `deletion-v2` certificate.

Logical structure:

```text
Certificate
  format-version
  execution-profile
  original-artifact
  application-artifact
  macro-transformation
  lambda-transformation
  intermediate-artifact
  reachability-invariant
  dispatch-evidence
  primitive-dependencies
  ordered-deletion
  reduced-artifact
  proof-steps
  final-theorem
```

Every field must have a canonical encoding, bounded decoding rules and explicit validation semantics.

The certificate may propose facts, proof steps and intermediate objects. The checker reconstructs the expected theorem from locally selected inputs.

Bind each transformation to its exact predecessor and successor.

Reject:

- Unknown certificate versions.
- Unsupported rules.
- Duplicate or missing fields.
- Invalid or forward proof references.
- Forged theorem handles.
- Unexpected axioms.
- Hidden premises.
- Cyclic derivations.
- Trailing data.
- Missing final conclusions.
- Substituted artifacts or profiles.

### M10.2 — Shen proof kernel

Extend the existing Shen proof development with the minimal inference machinery needed by the actual preservation arguments.

Support:

- Typed syntax and binding.
- Capture-avoiding substitution.
- Equality, congruence and rewriting.
- Assumption introduction and discharge.
- Universal and existential reasoning.
- Structural and well-founded induction.
- Recursive definition principles.
- Operational transition induction.
- Simulation and divergence reasoning.
- Checked composition of preservation theorems.

Reuse audited ideas and source material with provenance and notices where applicable.

The native checker must remain self-contained. No HOL4, ANVIL, external solver or Python proof oracle is required by the normal replay path.

### M10.3 — Native proof producer

Implement the producer in Shen.

The existing optimizer remains an untrusted candidate generator.

The producer must:

1. Decode the original artifact independently.
2. Decode the proposed reduced artifact.
3. Reconstruct each initializer edit.
4. Produce the reachable-state invariant.
5. Derive registration requirements.
6. Produce dynamic dispatch evidence.
7. Construct the intermediate artifacts.
8. Produce ordered deletion evidence.
9. Construct the compositional derivation.
10. Return an inert certificate.

Permit heuristic candidate generation and conservative analysis. Require the checker to validate every proof-relevant result independently.

### M10.4 — Immutable artifact handoff

Extend the existing snapshot work to cover the complete proof and builder pipeline.

- Read each named input once into private immutable storage.
- Verify canonical inventory order and file identity.
- Reject missing, additional, aliased or substituted files.
- Bind profile and application bytes before proof construction.
- Ensure the checker and builder consume identical artifact contents.
- Verify resulting build inputs and retained evidence.
- Exercise substitution during decoding, checking and builder handoff.

Use digests for identity reporting and corruption detection. Establish the mathematical theorem over the actual byte sequences.

### M10.5 — Formal checker soundness

Define a formal acceptance relation independently of the Shen implementation.

Prove:

```text
decoder_acceptance_sound
inference_rule_sound
proof_context_sound
inductive_certificate_sound
transformation_certificate_sound
certificate_composition_sound
abstract_acceptance_sound
```

For every successful abstract replay, derive the exact locally expected theorem with only the approved dependencies.

### M10.6 — Executable refinement

Establish a semantics for the Shen checker subset sufficient to cover every reachable checker operation.

Connect:

```text
Actual Shen execution
        ↓
Executable decoder result
        ↓
Executable inference replay
        ↓
Formal acceptance relation
        ↓
Semantic preservation theorem
```

Prove representation relations for:

- Byte lists and decoded syntax.
- Numbers, symbols and strings.
- Environments and substitutions.
- Proof contexts and theorem handles.
- Ordered proof steps.
- Error and refusal outcomes.
- Resource counters.

Prove that executable success implies formal success. Also establish that malformed, unsupported or exhausted executions cannot return acceptance.

Document the remaining trusted Shen runtime and implementation assumptions separately from the mathematical checker theorem.

Differential testing supports this work. It does not discharge T17.

### M10.7 — CLI integration

Retain existing workflows and introduce an explicitly experimental v2 selection.

Proposed interfaces:

```sh
yggdrasil shake --strict --certificate-version 2 \
  tests/fib.shen output/fib

yggdrasil verify --certificate-version 2 output/fib

yggdrasil verify --certificate-version 2 --hol4 output/fib

yggdrasil verify --certificate-version 2 --json output/fib
```

Preserve current strict behavior when the new option is absent.

Structured verification output must distinguish:

| Status | Meaning |
|---|---|
| `STRUCTURAL` | Ordered artifact checks succeeded |
| `PROVED` | Applicable theorem was established for the declared profile |
| `UNKNOWN` | Required evidence is missing |
| `REFUSED` | The input violates an admission or checker rule |
| `DEFERRED` | Explicitly excluded work, such as machine-code verification |

Only terminal semantic acceptance may produce a successful v2 verification result. Never silently fall back to ordinary extraction or v1.

**M10 completion gate:** Standalone Shen replay and independent HOL4 audit establish corresponding judgments for the same exact artifacts. The executable checker refinement theorem connects successful replay to the preservation result.

---

## 7. M11 — Qualification, independent reproduction and publication-ready research

**Primary obligations:** T18 and end-to-end validation of T01–T17.

### M11.1 — Clean reconstruction

Build a versioned evidence package containing:

- Exact source revision and working-tree inventory.
- Tool versions and prepared builder identity.
- Original programs and kernels.
- Intermediate and reduced artifacts.
- Native certificates.
- Independently reconstructed HOL4 statements.
- Theorem conclusions and dependency inventories.
- Explicit assumptions.
- Negative-control outcomes.
- Dispatch and primitive ledgers.
- Execution comparisons.
- Resource measurements.
- Verification manual and paper.

Reconstruct everything in a new private directory using only declared inputs.

Demonstrate that no undeclared prior build products, temporary directories, local proof images or cached results are required.

Run native reproduction in an environment without HOL4 or ANVIL available. Run the independent HOL4 audit separately.

### M11.2 — Mandatory regression corpus

Preserve the historical corpus and its expected dispositions.

| Corpus | Required coverage |
|---|---|
| Original thirteen applications | All original outcomes |
| Six additional counterexamples | All distinguishing behavior |
| Six selected strict execution pairs | Exact executable comparison |
| Four held-out service applications | Independent generalization evidence |
| Existing 84 launches | Frozen experimental reproduction |
| Existing proof-kernel mutations | Complete replay |
| Literal-assignment fixture | Positive transformation control |
| Live and dead recursion | Correct retention and deletion |
| Macro and lambda observers | Distinguishing behavior preserved or refused |
| Both evaluator policies | Explicitly recorded disposition |

Keep expected failures visible. A matching failure is evidence about behavior and must not disappear from the report.

### M11.3 — New mutation campaign

Every new proof rule and transformation must have a negative control.

| Mutation | Required result |
|---|---|
| Remove a required registration | Refusal |
| Reorder duplicate registrations | Refusal |
| Change closure captured environment | Refusal |
| Change callable arity | Refusal |
| Introduce a native table observer | Refusal or justified retention |
| Observe registry emptiness | Refusal or justified retention |
| Observe registry length | Refusal or justified retention |
| Invoke runtime expansion | Refusal or justified retention |
| Escape a stored macro procedure | Refusal or justified retention |
| Compute registry symbol dynamically | Refusal or justified retention |
| Access registry through a helper | Refusal or justified retention |
| Access registry through an error handler | Refusal or justified retention |
| Enumerate dictionary contents | Refusal or proved equivalence |
| Observe a hidden bucket count | Refusal or proved equivalence |
| Reintroduce a deleted callable through a handler | Refusal |
| Substitute an intermediate artifact | Refusal |
| Swap application certificates | Refusal |
| Change execution profile | Refusal |
| Redirect a proof reference | Refusal |
| Omit a final proof step | Refusal |
| Change a retained body | Refusal |
| Truncate or extend a witness | Refusal |
| Supply deletion-only evidence against the original kernel | Refusal |
| Exhaust checker resources | Refusal |

Distinguish input-binding refusals from semantic refusals. For semantic mutation tests, construct independently valid mutated input snapshots so that the intended semantic check is actually exercised.

### M11.4 — Independent review

Require separate review of:

1. Operational semantics and execution profile.
2. Reachability invariant and dispatch completeness.
3. Metadata and closure preservation.
4. Primitive and port correspondence.
5. Native kernel soundness.
6. Executable refinement.
7. Artifact integrity and builder handoff.
8. Qualification claims and paper.

For every integration, require fresh independent replay from the exact source snapshot.

Record findings, resolutions and unresolved assumptions. Do not allow the implementation author to supply the sole qualification judgment for their own proof.

### M11.5 — Benchmarking

Measure the following artifacts for both applications:

- Original full kernel.
- Existing ordinary extraction.
- Deletion-v1.
- Experimental 55% candidate.
- Macro-restored fallback.
- Final semantically justified candidate.

Record:

| Metric | Measurement |
|---|---|
| Kernel bytes | Exact encoded kernel |
| Application bytes | Exact unchanged application |
| Retained definitions | Ordered decoded inventory |
| Deleted definitions | Ordered deletion witness |
| Registration count | Actual installed sequence |
| Certificate bytes | Canonical witness |
| Proof generation | Wall time, CPU and peak memory |
| Native replay | Wall time, CPU and peak memory |
| HOL4 audit | Fresh audit time and peak memory |
| Image size | Prepared executable artifact |
| Startup | Repeated cold and warm launches |
| Application execution | Repeated runtime measurements |
| Behavior | Output, effects, result, error and exit |

Use randomized paired execution order and report medians, dispersion, sample counts and machine conditions. Preserve raw observations.

Benchmark the proof overhead separately from application runtime.

### M11.6 — Research paper and practical manual

Complete the second paper:

**Proof-Producing Extraction of KLambda Programs**

Retain the existing empirical paper unchanged.

The completed manuscript should cover:

1. Problem statement and contributions.
2. Observable initialization state.
3. Counterexamples to unrestricted equivalence.
4. Operational KLambda semantics.
5. Heap, closure and metadata relations.
6. Proof-producing reachability analysis.
7. Dynamic dispatch and recursive deletion.
8. Application-specific initialization transformations.
9. Two-way simulation and maximal behaviors.
10. Shen-native proof kernel.
11. Executable checker refinement.
12. Independent HOL4 audit.
13. Experimental methodology and results.
14. Trusted assumptions, limitations and related work.
15. Reproduction instructions.

Provide editable Typst source and PDF.

Every headline claim must link to a theorem, checked artifact, measured result or explicitly identified open obligation.

---

## 8. T01–T18 completion matrix

Maintain the existing theorem ledger as the authoritative source of status.

| Obligation | Required final evidence | Milestone |
|---|---|---|
| T01 | Formal decoding of complete ordered original and reduced artifacts | M7, M10 |
| T02 | Immutable byte-preserving checker and builder handoff | M10 |
| T03 | Independent construction of profile, theory and expected goal | M7, M10 |
| T04 | Retained definition correspondence with separately justified initialization edits | M7–M8 |
| T05 | Complete operational roots, including callbacks and handlers | M8 |
| T06 | Complete computed target sets and exact arities | M8 |
| T07 | Inductively derived reachable lookup avoidance | M8 |
| T08 | Source-derived initialization and metadata preservation | M7–M9 |
| T09 | Primitive and port correspondence | M9 |
| T10 | Two-way simulation between distinct programs | M8–M9 |
| T11 | Adaptive interaction equality | M9 |
| T12 | Normal result, output and exit preservation | M9 |
| T13 | Exceptional behavior and handler preservation | M9 |
| T14 | Infinite interaction and silent divergence preservation | M9 |
| T15 | Full composed application preservation | M9 |
| T16 | Abstract certificate soundness | M10 |
| T17 | Actual executable checker refinement | M10 |
| T18 | Exact-snapshot application theorem instantiation | M10–M11 |

Each obligation records:

- Status.
- Exact theorem statement.
- Implementation and proof locations.
- Dependencies.
- Remaining assumptions.
- Application and profile coverage.
- Source and artifact digests.
- Independent replay command.
- Most recent verified result.
- Next executable gate.

A local lemma or successful fixture may advance an obligation while its end-to-end judgment remains UNKNOWN.

---

## 9. Execution organization

Use parallel implementation lanes with exclusive ownership and dependency-aware integration.

| Lane | Responsibility |
|---|---|
| A | Formal decoding, source binding and immutable artifact handoff |
| B | Boot-state relation, heap identity and macro preservation |
| C | Lambda registrations, dictionaries, aliases and closure behavior |
| D | Operational machine, reachable-state invariant and dynamic dispatch |
| E | Primitive semantics, original printer and application execution |
| F | Shen-native kernel, proof production and certificate replay |
| G | Executable refinement and independent HOL4 correspondence |
| H | Counterexamples, mutation testing and independent qualification |
| I | Evidence packaging, benchmarking, manual and paper |

Freeze shared semantic definitions before integrating dependent proofs. Assign one owner to each shared interface.

### Integration sequence

| Integration | Required result |
|---|---|
| R0 | Reproduced source snapshot and baseline |
| R1 | Formal decoder and shared execution profile |
| R2 | Genuine related initialization stores and ordered transition proofs |
| R3 | Operational reachable-state invariant |
| R4 | Complete computed dispatch and observation restrictions |
| R5 | Source-derived macro and registration preservation |
| R6 | Primitive and original application correspondence |
| R7 | Full-to-reduced application theorem |
| R8 | Native certificate generation and replay |
| R9 | Executable acceptance refinement |
| R10 | Independent exact-snapshot qualification |

At each integration:

1. Record the actual source snapshot.
2. Run focused positive and negative tests.
3. Perform a fresh independent replay.
4. Reconcile returned changes and proof dependencies.
5. Update theorem and assumption ledgers.
6. Continue remaining independent work while investigating failures.

Do not stop after the first successful restricted theorem, structural certificate or passing executable comparison.

### Required recurring checks

Run the established baseline with the prepared 0.24 builder and absolute K14 tool path.

```sh
export PREPARED_JIT_024 HOLMAKE
export YGGDRASIL_HOST="$PREPARED_JIT_024/build/shen-jit"

python3 -B verification/foundations/clean.py

make research-check

go test -count=1 -timeout 10m ./...

make -C verification/preservation check
```

Add integrated targets for the completed research pipeline.

```sh
make preservation-native
make preservation-audit
make preservation-mutations
make preservation-applications
make preservation-refinement
make preservation-clean
make preservation-benchmarks
make preservation-paper
make preservation-qualification
```

Ensure the final qualification target reconstructs its inputs and fails closed when a required theorem, check, artifact or independent review is missing.

---

## 10. Final acceptance criteria

Both applications must independently satisfy every applicable gate.

### Semantic acceptance

- [ ] Original application bytes are unchanged.
- [ ] Original full-kernel bytes are independently decoded.
- [ ] Initialization preservation follows from actual execution semantics.
- [ ] Macro and lambda observation restrictions are derived.
- [ ] All reachable callbacks and handlers are covered.
- [ ] Every computed dispatch site has a proved disposition.
- [ ] Reachable lookup avoidance is derived.
- [ ] At least one unreachable recursive component is deleted.
- [ ] Primitive dependencies and port assumptions are explicit.
- [ ] Original printer behavior is preserved.
- [ ] Normal results, failures and exit behavior are preserved.
- [ ] Ordered interactions and adaptive responses are preserved.
- [ ] Termination and divergence are preserved.
- [ ] T01–T18 have validator-compatible evidence for the declared scope.

### Engineering acceptance

- [ ] Fibonacci kernel is at most 169,840 bytes.
- [ ] Symbolic kernel is at most 169,840 bytes.
- [ ] The two kernels are distinct and independently justified.
- [ ] Each kernel exercises a genuine initialization transformation.
- [ ] Native Shen certificate production and replay succeed.
- [ ] Native replay operates without HOL4 or ANVIL.
- [ ] Independent HOL4 K14 audit succeeds.
- [ ] Executable checker success implies the formal preservation judgment.
- [ ] All mandatory regression and mutation cases receive their expected dispositions.
- [ ] Ordinary extraction and deletion-v1 remain compatible.

### Research acceptance

- [ ] Clean reconstruction succeeds.
- [ ] Exact source and artifact inventories are verified.
- [ ] Independent review is complete.
- [ ] Theorem and assumption inventories are complete.
- [ ] Performance measurements and raw results are reproducible.
- [ ] The second Typst manuscript and PDF are complete.
- [ ] The practical verification manual reproduces the complete workflow.
- [ ] The original empirical paper and frozen evidence remain unchanged.

### Failure policy

If a required registration or reachable definition must be restored, restore it and recompute the candidate. If the resulting kernel exceeds the size target, record the engineering failure and continue investigating semantically justified alternatives.

If a theorem remains unproved, retain UNKNOWN and identify the exact missing judgment. Complete all independent work that remains possible.

**Never weaken the observation contract, introduce an unsupported axiom, omit a distinguishing observer or promote empirical agreement to formal preservation to recover the size result.**

The project is complete when both original applications have independently replayable, executable, source-bound preservation proofs and satisfy the engineering target for the declared execution profile.
