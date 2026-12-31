# Verification foundations

**T01–T18 remain UNKNOWN end to end.** [Current evidence and open gates](EVIDENCE.md) supplement the frozen [ledger](../ledger.md). No new CLI acceptance path exists.

[Experimental candidates and proof boundaries](CANDIDATES.md) cover the
size measurements, retained metadata, counterexamples and conditional boot graph.

## Unit A · recursive closure

For arbitrary type A, predicate P on A and finite lists xs and ys, prove

    closed P xs ∧ closed P ys ⇒ closed P (append xs ys)

Here closed means every member satisfies P. The predicate can later represent
membership in a retained set. This lemma alone says nothing about which
members are reachable.

The proof language has two local contexts. In the empty case only the
right list is known closed. In the successor case the arbitrary head
satisfies P, the tail is closed and the induction hypothesis supplies
closure of the appended tail. Each context has its own backward indices.
The checker fixes the motive and all variables by position. There is no
user substitution, theorem import or assumption instruction.

The independent K14 statement uses EVERY and APPEND. It checks the
mathematical lemma. Correspondence to the Shen interpreter remains open.

## Direct calls · partial T04, T05 and T07

A definition is a unique string paired with an ordered list of nullary calls.
The stack starts with boot, application and a fixed callback suffix. Each
lookup replaces its head with the body before continuing. Empty stacks stop.
Admission excludes missing reachable names. In this model the only observable
events are lookups and their answers. No values, handlers, mutation, primitive
effects, dynamic dispatch, delayed scheduling or adaptive input are modeled.

The Shen decision procedure checks the ordered deletion against the supplied
roots. K14 derives the sealed environment from admission and instantiates the
existing stack theorem, including an example deleting a mutually recursive
component. The appended lists in the stack proof use HOL's EVERY_APPEND.
The standalone closure replay is independent of that proof.

## Local evidence · 30 December 2026

Base d843bbf81c88ec3239d980a7fe43fda3ad0ec82f plus the working sources.
From the repository root with absolute YGGDRASIL_HOST and HOLMAKE paths:

    (cd verification/foundations && shasum -a 256 -c SHA256SUMS)
    make -C verification/foundations native
    make -C verification/foundations audit

Both passed on Shen 43.9 / JIT 0.24 and HOL4 K14. The native target needs
only Shen. Trust the host, the fixed induction schema, its two append
equations, closure introduction and the context and reference checks in
recursive.shen. The report names no additional axioms. The checker accepts
in-memory data supplied by trusted test code, with 256 instructions per
case. It has no external proof reader. rows.shen is a separate experimental
decision procedure. Neither file participates in CLI acceptance.

The byte-level extension fixes the boot symbol internally and extracts all
application calls. See [the direct fragment and proof scope](EVIDENCE.md).
Run the native checks, K14 audit and the two full export comparisons together
with the following command.

    make -C verification/foundations check

For the isolated candidate and observer experiments, prepare the disposable observer
builder as in [the boot guide](../boot/README.md) and set PREPARED_JIT_024
to its absolute directory. This additional target runs the two original
controls and the explicit interventions in temporary directories.

    make -C verification/foundations experiment PREPARED_JIT_024="$PREPARED_JIT_024"

A successful experiment includes the expected observer differences. Its exit status
does not authorize the edit. No edited image survives the temporary directory.

For a source-bound replay, export absolute paths for YGGDRASIL_HOST and
HOLMAKE. Optionally export PREPARED_JIT_024 to repeat the 84 launches and
compare the record. The following command verifies and copies the three
source inventories into a fresh private directory before running the tests.

    python3 -B verification/foundations/clean.py
