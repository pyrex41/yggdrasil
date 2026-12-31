# Yggdrasil · Proof-producing extraction in Shen

**Implementation plan, 30 December 2026** · [Start a goal](GOAL.md) · [Current checker](strict.md) · [Experiments](README.md)

## 1. What success looks like

A developer asks for a smaller runtime. Yggdrasil presents the actual changes, proves the supported changes in Shen, and gives a specific reason for each refusal. A second invocation can replay the proof offline against the supplied reference and candidate. No sibling repository, external solver, OCaml installation or external proof assistant is needed for native replay.

The research target is the ordinary optimizer's Fibonacci result. For every difference from the full export, show which rule licenses it, what the checker established and which differences still require retaining code. Recover useful application-specific reductions for recursive numeric and symbolic programs. Keep the ordinary optimizer as the candidate producer. Keep strict extraction opt-in.

### Starting measurements to reproduce

| 43.9 artifact | Kernel Kλ bytes | Interpretation |
|---|---:|---|
| Full reference | 339,680 | Includes synthesized initialization |
| Existing strict deletion-v1 | 336,298 | 16 deletions, same kernel for all six measured apps |
| Ordinary Fibonacci | 19,535 | Target to explain and validate |

These are historical Kλ sizes. Refresh them on the pinned sources before comparing. Report executable size separately. The first strict rule looks for a name occurring once in the entire kernel and absent from the application. It cannot remove a dead mutually recursive group. The initializer alone was about 72 KB. Substantial reduction requires addressing boot.

The ordinary table fix conservatively retains registries. The ordinary computed-call fixture still differs from full execution. Preserve it as a negative control. Three initialization probes fail on both sides. A successful preservation argument can include a matching failure.

### Completion gates

1. Standalone Shen proof replay checks an externally fixed proposition over the exact bundle, fails closed on unsupported behavior, reports dependencies and passes independent negative controls.
2. Both Fibonacci and recursive symbolic substitution beat deletion-v1 on the same reference, produce different kernels, and exercise removal of a dead component and a justified initialization transformation. Require a substantial measured result as well. Use at least 50% reduction in kernel bytes on both as the initial engineering gate. This is a proposed target, not a mathematical threshold. Publish the actual gap to ordinary extraction even if this gate passes. Never lower it to declare success.
3. Derive the no-deleted-lookup premise for the admitted fragment, including boot. Establish preservation of the stated observations and connect successful execution of the actual checker to the formal acceptance predicate. Conditional lookup proofs alone leave this gate open.
4. Reproduce the evidence from a clean source snapshot, exercise the packaged CLI, and deliver the paper, manual, proof inventory and raw measurements. Report qualification by exact revision, profile and port. No automatic release, push or publication.

## 2. Architecture and trust

```mermaid
flowchart TD
  F[Full export and fixed contract] --> O[Existing Shen optimizer]
  O --> C[Candidate and untrusted witnesses]
  F --> S[Independent decoder and statement builder]
  C --> S
  C --> P[Shen proof construction]
  P --> D[Inert derivation]
  D --> K[Local Shen HOL kernel]
  S --> K
  K --> A{Exact theorem and allowed dependencies?}
  A -->|yes| V[Validated candidate bytes]
  A -->|no| R[Refusal with failed obligation]
  V --> B[Port builder and differential tests]
  S -. independent audit .-> H[Existing HOL4 K14 replay]
```

Use a small **HOL Light-style** kernel implemented in Shen. This describes a logic and inference discipline. Do not claim HOL Light or HOL4 binary, library or proof compatibility. Keep the existing HOL4 development and `verify --hol4` independent. Document the propositions the two paths share and where their semantics differ. Búri integration and native machine-code proofs remain deferred.

**Trusted until discharged.** Fixed logic and definitions, term and artifact decoders, construction of the expected judgment, the small inference kernel, the checker-to-executable link, and runtime behavior. Record each assumption explicitly. The Go launcher handles files, byte binding, resource limits and subprocesses. The optimizer, Datalog, Prolog search, tactics, cached results and supplied certificates have no authority to declare a theorem. Never load application or certificate text into the proof process as Shen code.

### Selective reuse

Use ANVIL only as a pinned source reference. The inspected upstream commit is `5cf75e1b63fc7409ce39cef3eb884335cee2f794`, file `tools/hol-kernel.shen`, Git blob `57eedb63fdce8ba4f68ef65658625005e9be8c0f`. Inspect that object directly if the sibling checkout differs. Preserve sibling changes. Do not merge, modify, install or require ANVIL. Once imported, prove the build works with no sibling checkouts or network.

| Component | Decision |
|---|---|
| Typed terms, alpha equality, free variables, capture avoidance | Audit and adapt the minimum working functions into a local namespace |
| Reflexivity, transitivity, application congruence, abstraction, beta, assumption, equality modus ponens, deduction antisymmetry, term and type instantiation | Review side conditions individually. Keep only exercised primitives and explicitly inventory the rest |
| Derived logic, definitions, induction | Separate modules. Introduce definitions only through checked conservative rules. Add induction only when a stated goal requires it |
| ANVIL CLI, bundle checker, e-graphs, SMT, arithmetic tower, THORN, domain compilers | Exclude from the initial import |
| Búri, Meta-spec, HOL4 | Architectural references and optional independent audits only |

Keep adapted Shen under `verification/shen/`. Record the revision, blob, source ranges, retained functions, changes, rationale, local digests and upstream license in a provenance file. Preserve the complete upstream notice and disclaimer in source and binary distributions alongside existing notices. No import of repository snapshots. Measure source lines, shipped bytes, loaded definitions, cold startup and replay cost. Require a named theorem and transitive dependency justification for every addition. Keep proof modules off the ordinary shake startup path.

Known hazards from the inspected revision must become regressions. The upstream failure helper catches its own assertion. Trap only the operation under test, and assert the rejection outside the trap. A deliberately successful negative control must fail the suite. The upstream CLI law counter can report success without replaying each law. A bundle containing a false final law must fail even after many valid ones. Never accept a theorem by label, count, printed sentinel alone or membership in an axiom list.

## 3. Contract and proof obligations

Let B and R be the exact full and reduced ordered artifacts, E the independently selected execution profile, and W an untrusted witness. Before proof coding, write the statements, dependency graph, assumptions, expected failures and status ledger in the repository. Keep open goals outside the trusted theorem set.

```text
WellFormed(E,B) and Accept(E,B,R,W)
  implies for every permitted input and environment response strategy
      Behaviors(E,B) = Behaviors(E,R)
```

Observe ordered external requests and responses, visible output, returned values, exceptions, exit and termination, including divergence. Compare higher-order results only through defined observations or reject them. Explicitly model the boot store, globals, tables and port entry roots. Use unbounded abstract resources initially. Address timing, memory, resource exhaustion and native transfer separately. A bounded run that times out is UNKNOWN. Stock JIT versus full export is a separate experiment.

| IDs | Statement family | Evidence required |
|---|---|---|
| T01–03 | Decode unambiguously, bind bytes, order, profile and exact goal | Round trips, parser agreement, changed-input rejection, formal decoder boundary |
| T04–07 | Body equality, retained closure, supported dispatch and lookup | Root completeness and transition invariant including recursion, partial application excluded initially |
| T08–10 | Initial stores related, primitive agreement, step simulation | Boot and application phases, continuation and exception cases |
| T11–15 | Effects, normal and exceptional returns, divergence, deletion preservation | Two-way behavior argument with progress for silent steps |
| T16 | Abstract checker acceptance implies preservation | Quantified theorem with every side condition visible |
| T17 | Actual executable checker acceptance implies abstract acceptance | Link exact Shen/Kλ checker, decoder and verdict path. Independent audit of the trusted kernel |
| T18 | Successful bundle replay implies the artifact-specific result | Instantiate the theorem on decoded bytes, reject stale or mismatched proofs |

Keep separate statuses for TESTED, CHECKED, PROVED, QUALIFIED, REFUSED, UNKNOWN and DEFERRED. Record model, scope, hypotheses, axioms, source digests, tool versions, command and fresh replay result. No admissions, fabricated theorem values, assumed goal, circular proof or reduction in quantified scope.

## 4. Delivery sequence

### M0 · Freeze the question and the evidence

- Preserve the existing working tree, including untracked kernel, checker, experiments and proofs. Use an isolated workspace based on a verified snapshot containing the work. Do not start from a stale HEAD that omits it. Exclude unrelated user archives and generated scratch files.
- Keep kernel 43.9, upstream JIT 0.24, Go 1.27 and audit HOL4 K14 pinned. Retain 43.7 compatibility. Record the precise input tree and tool digests. Follow repository bootstrap pins separately from the research host.
- Run baseline, counterexamples, checker tests and HOL4 audit. Reproduce the six strict and thirteen ordinary pairs under both builder policies. Preserve historical evidence separately.
- Produce the Fibonacci difference report first. Classify every removed or changed definition, lambda registration, macro, signature, arity, export, initialization action, error rewrite and manifest change. Account for bytes exactly, with no double counting. Identify the first unresolved obligation for each group.
- Write T01–18 and a dependency matrix before new proofs. Recheck current HOL4 statements against claims. The current bundle adapter compares canonical spans and assigns shared symbolic bodies. It does not prove that Kλ never dispatches to a removed name.

**Gate:** a repeatable baseline, a complete delta inventory and a falsifiable ledger.

### M1 · Establish the small local logic

- Begin with equality, typed application and binding. Distinguish variables by name and type. Check well-formed terms, substitution freshness, alpha equivalence, instantiation and all rule side conditions. Keep definitions and theorem handles private to a fresh replay session.
- Use a closed interpreter for inert proof steps and a private theorem table. Reject foreign, forged or stale references. Never execute a supplied closure. Exclude public axiom creation, mutable rule replacement and reset from the production interface. Do not rely on a dynamic closure seal alone.
- Start with no additional axioms. Report primitive rules, built-in types, definitions and extra axioms separately. If later goals need choice or infinity, document the exact formulas and isolate them in a reviewed foundational profile. Never accept arbitrary bundle-selected foundations. Reject undeclared dependencies and hidden premises.
- Prove the congruence smoke theorem and at least one genuinely recursive result. Show the exact conclusion and empty undischarged hypothesis set. Test false goals, capture, type confusion, cyclic definitions, invalid induction, reentrancy, malformed proof indices and a changed final conclusion.

**Gate:** run the local tests offline with Shen/JIT alone. Report the actual trusted source inventory and compare it with the 1,885-line source reference.

### M2 · Build the native replay path

- Preserve `deletion-v1` and the ordinary CLI. Introduce a distinct versioned `deletion-v2` bundle. During development select it explicitly with `shake --strict --profile deletion-v2 PROG NEWDIR`. Keep v1 readable after v2 qualification.
- Keep `full/`, `reduced/`, `contract.kl` and `certificate.kl`. Add inert `proof.kl` and provenance. Bind all ordered user files, manifests, kernel, bootstrap, port profile, exact checker and theory versions. Hashes are indexes and change detectors. Reconstruct and check the actual content.
- The independent decoder builds the expected goal from artifacts and a locally allowed contract. The producer supplies proof hints only. Replay a topologically ordered proof DAG with explicit typed operands and earlier-node references. Verify the exact final proposition modulo checked alpha equivalence, permitted premises and dependency closure. Reject unknown tags, trailing forms, duplicates, path traversal, symlinks, ambiguous manifests and stale versions.
- `verify DIR` dispatches by contract. Native v2 verification must need no HOL4 installation. `verify --hol4 DIR` runs the supported independent audit and refuses unsupported profiles explicitly. `explain DIR` identifies roots, deletion rules, dependencies, costs and the first failed obligation. Never imply a stronger theorem than the completed replay.
- Stage output privately, verify the same immutable snapshot that will be published, and atomically publish only on success. Use bounded byte, depth, step, wall-time and memory limits with named diagnostics. Never translate exhaustion into acceptance. Exercise clean, interrupted, malformed and concurrent runs.

**Gate:** an altered proof, omitted last step, changed declaration, substituted application or tampered table fails even when the test regenerates all untrusted hashes.

### M3 · Replace isolated deletion with checked reachability

- Reuse the current optimizer's graph and proposed retained set as hints. Independently derive mandatory roots from startup, ordered application forms, allowed exports, primitive callbacks and port entry points. Reconstruct direct callees from retained Kλ with lexical scope and arity checking.
- Check root inclusion, exact retained bodies and order, and closure of every retained body. Minimality is unnecessary. Delete entire unreachable chains and strongly connected components. Demonstrate a dead mutually recursive pair is removed and a live one survives.
- Define a first-order Kλ fragment covering recursion, conditionals, lexical bindings, primitive data and output. Explicitly refuse unmodeled dispatch, partial or excess arguments, computed names, evaluation, loading, native overrides and higher-order escape. Validate boot separately. Never exempt a reachable kernel function merely because its name is trusted.
- Prove a reachable-state invariant over environments, continuations and calls. Derive the existing lookup premise from the invariant. Establish finite and infinite behavior preservation for the supported fragment. Reproduce the existing finite-row, subsequence, adaptive lookup, table and direct-write lemmas in Shen and compare statements with HOL4.

**Gate:** real application-specific closures with unchanged initialization, measured against v1. If boot retains nearly everything, record the exact blocking roots and proceed to M4.

### M4 · Verify initialization and metadata transformation

- Preserve original execution order. Classify every action by possible reads, possible and guaranteed writes on normal completion, escapes, exceptions, side effects and possible nontermination. Separate successful initialization from preservation of an existing failure.
- Begin with dead, total, effect-free literal writes. Work backwards over ordered actions. Drop a write only when its evaluation is observationally inert and the location cannot affect subsequent observations before a guaranteed overwrite. Unknown aliases, delayed execution or port reads retain the action.
- Separate code, names, arity, signatures, exports, lambda entries, macros and property vectors. A name can remain observable without its body. If it can be invoked, retain the body too. Preserve list order, multiplicity and lookup behavior. Require independent witnesses for removing or rewriting any table.
- Add one theorem and negative fixture set per rule. Start with literal writes, then unobserved registration groups, then macro and signature reduction. Keep read-data refusal when trimming would change an observation or enable evaluation. Keep error rewriting out of strict equality unless a distinct refinement contract is established.
- Re-evaluate the ordinary Fibonacci delta after every rule. For unsupported transformations regenerate a more conservative candidate and recheck it from the beginning. Never silently select the ordinary output.

**Gate:** verified boot and application composition for admitted cases, measured reductions on numeric and symbolic programs, and preservation or explicit refusal of all table probes.

### M5 · Close the implementation gap

- State and prove the connection between the executable Shen replayer, its compiled Kλ, abstract inference rules and acceptance result. Include malformed input, scope, exact goal matching, failure paths and the external decoder boundary. Avoid relying on the same unverified component to attest to its own correctness.
- Use independent HOL4 work locally for trust-critical refinement and cross-checks. Preserve the Shen-first user path. If the proof kernel or execution link remains assumed, publish that precise conditional result and leave T17/T18 open.
- Bind a validated snapshot to the port handoff. Test loader semantics, initialization order, native overrides, primitive behavior, case-sensitive symbols, metadata and error reporting. Keep the experimental bare-image builder separate from qualified port claims.

**Gate:** independent clean replay and an assumption audit tracing every release claim to the exact theorem and source. No claim of verified machine code.

### M6 · Measure, write and package

- Compare stock, full, ordinary, v1 and each admitted v2 rule group. Include Hello, Fibonacci, symbolic substitution, recursion and dead cycles, Prolog, readers, macros, computed calls, conditional writes, helper/thunk reads, failures, multi-file inputs and held-out applications. Count refusals and unknowns in the denominator.
- Report kernel and initializer bytes, definitions, registrations, certificate size, checker footprint, generation and replay cost, peak memory, executable bytes, cold start and steady execution. Distinguish graph construction, root traversal, Warshall and Datalog work. Use at least 12 fresh graph processes and 30 measured launches per qualifying standalone configuration. Randomize order and report distributions and hardware.
- Add reproducible Make targets for native replay, mutations, differential execution, benchmarking, proof audit, paper and qualification. Run the native path with sibling repositories absent, outside network access after provisioning, and with HOL4 unavailable. Run the independent audit separately. Preserve machine-readable results and bounded logs.
- Keep a human-readable paper in editable source with reproducible PDF, a practical CLI tutorial, refusal guide, port contract and theorem ledger. Lead with the original observer and the corrected result. Explain the 1% control and show exactly where additional savings came from. Verify related work and identify remaining limitations.

**Gate:** fresh reproduction from a clean tree, complete evidence, no unexplained discrepancies in accepted cases, and an honest accounting of every unproved obligation.

## 5. Working protocol

Make each milestone independently reviewable. Record the current revision, commands, evidence location, failures and next executable gate after each. Continue through independent work when a gate fails. Do not change a theorem, test oracle or workload to conceal failure. If a proof exposes an incorrect transformation, preserve the counterexample, disable that transformation in strict mode and repair the assumption or implementation. Keep separate development and audit runs. Do not change sibling projects or publish externally.
