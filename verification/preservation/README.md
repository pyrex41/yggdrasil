# Observable initialization • research replay

**Both applications remain UNKNOWN.** This directory adds a restricted M7
proof, an abstract machine and structural replay. It grants no CLI acceptance.
The original inventories and the empirical paper remain independent.

## Reproduce

Start at the repository root. Set PREPARED_JIT_024 to the prepared 0.24
source/build directory and HOLMAKE to the absolute K14 Holmake executable.
Use the prepared 43.9 host for Go tests too.

```sh
export PREPARED_JIT_024 HOLMAKE
export YGGDRASIL_HOST="$PREPARED_JIT_024/build/shen-jit"
"$YGGDRASIL_HOST" --version
python3 -B verification/foundations/clean.py
make research-check
go test -count=1 -timeout 10m ./...
make -C verification/preservation check
make -C verification/preservation paper
```

Run `make -C verification/preservation native` for the Shen path alone.
It requires Go and Python for artifact generation, pin checks and comparison.
It uses neither HOL nor ANVIL. The separate `audit` target rebuilds theories
in a temporary directory. Run both via `check` to bind the concrete theory
text to the decoded inputs. Redirect `python3 -B verification/preservation/replay.py`
to a temporary file to inspect differences from ledger.json. Never promote a
changed ledger automatically.

The starting tree was d843bbf81c88ec3239d980a7fe43fda3ad0ec82f with local
work. Its 592-file inventory digest was
`d4fc7fe1447352e5b31884def5103fe324605fba0fd1a323c48c3d9ad6b45c69`.
Recompute before adding this directory with
`git ls-files -co --exclude-standard -z | xargs -0 shasum -a 256 | shasum -a 256`.
The current replay uses the three earlier inventories plus the files here.
The local K14 and native check used 15.76 seconds elapsed and 351,272,960
bytes maximum RSS as reported by Darwin time -l. Go 1.27.0, Python 3.15.2,
Typst 0.15.1 and Shen/JIT 0.24 were used. The isolated foundations replay
matched the recorded 84 launches. No new timing claim follows from those runs.

## What is checked

* Python verifies the application, full input, selected port sources and
  reduced digests against the frozen records. It rebuilds the candidate from
  the ordinary hint. The hint does not supply the native edit policy.
* Shen parses the full artifact and derives half-open byte edits for the
  macro RHS, omitted registration prefixes and their closing parentheses.
  It compares every remaining byte to the intermediate and invokes the
  existing ordered decoder and deletion checker on intermediate and candidate.
  Use yp.files only through the pinned harness. The Shen function alone
  trusts the original input and application selector. It returns a structural
  deletion judgment. It cannot certify an arbitrary initializer or port.
* The shared key list is a policy assumption. Direct application heads,
  intersected with original keys, account for the remaining registrations.
  The two policies differ by +, -, cn versus and, cons, cons?, hd,
  simple-error, tl. Direct syntax cannot establish a runtime table dependency.
  The 183 rows have 173 distinct keys. Neither candidate retains a repeated
  key. instancesScript uses sorted key indices and the first full-row index
  of each exact action byte string. Python regenerates both statements.
  K14 proves fib_ordered and symbolic_ordered by evaluation. The decoder
  and interning are trusted at this boundary.
* The native mutations change the callable, binding, arity, macro edit,
  intermediate, application selector and final witness. Swapped duplicates,
  native observer profiles, macro probes and handler reentry are refused by
  exact input binding. These refusals test scope only. They provide no
  semantic classification of new programs.

## Theorem and assumption inventory

All statements below are in preservationScript or machineScript and use the
existing metadata theory. No extra axioms are installed.

| Results | Scope |
|---|---|
| boot_state_rel, observable_lookup_agreement, boot_state_composition | Equal shared state, optional macro equality, equal lookups outside hidden lambda keys. Same property index function on both sides. |
| related_store_update, related_property_update, related_closure_installation | Shared writes and selective installs. One property vector, identical alias names, first-key replacement, possibly colliding buckets. Closures are inert code, arity and environment data. |
| macro_elimination, distinct_stores | A closed unary procedure and an empty registry are related when registry reads are excluded. A visible registry separates them. |
| step_preserved, read_preserved, boot_continuation_preserved | Induction over finite admitted lists, identical reads, first explicit failure and related final stores. |
| retained_occurrences, visible_iteration, visible_count, physical_count_counterexample | Ordered duplicates and client-specified visible lookups agree. Raw bucket length can differ. |
| delayed_jump, local_admitted, lockstep | Lookup resolves the same stored procedure and arity or faults. Equal stacks and environments. Local Fail is excluded. Raise uses a separate handler stack without general stack unwinding. |
| adaptive_prefix | For all fuel and history-dependent reply functions, the same safe instruction map on both sides yields equal prefixes including silent events and terminal events. |

## Remaining gates

- T01–T04 and T16–T18 need verified decoding, immutable handoff, independent
  goal construction and executable refinement. The existing deletion audit
  starts after the boot change. No proof links the byte edits to execution.
- T05–T08 require the original initial state and all reachable transitions.
  Refuse unproved deferred callbacks, vector rendering, registration shape
  during evaluation, assoc-set, map-h, prodbutzero, hash callback replacement
  and handler reentry. The 67-definition conditional graph excludes edges.
  The ledger lists every candidate dynamic site with zero-based half-open
  offsets. Null targets and theorem fields mean no operational bound.
  The retained macroexpand reads the registry. Literal inventory misses
  computed symbols, evaluation, loading, native inspection and escapes.
- T09–T15 require the original printer and applications, an allocation
  and identity model, actual exceptions and stack unwinding, and a relation
  between distinct code maps. A finite-prefix result for the abstract machine
  does not transfer termination, divergence or output to KLambda.
  See [primitive premises](primitives.md). No machine-code claim is made.

Restoring just the macro assignment and recomputing direct closure keeps
482 definitions including the original recursive witness pair. Both fallback
kernels still omit lambda registrations. Their sizes fail the target and
their semantics are also UNKNOWN. See [the draft](paper.pdf).
