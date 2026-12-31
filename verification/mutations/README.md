# Executable mutation campaign

`run.py` runs a small, bounded corpus against the current Shen checker. Every
case starts a fresh host process, has a ten-second timeout, and records the
expected acceptance disposition. The accepted case is the same three-row
fixture used by `checker/mutations.shen`. The negative cases cover missing
rows, altered bodies, deleted roots, lookup closure, dynamic evaluation,
duplicate or malformed identifiers, and malformed row shape.

Run `make -C verification/mutations check`. Use `make -C verification/mutations
report` to write `mutation-report.json` for evidence packaging.

This is checker qualification evidence. It does not establish application
semantic preservation or executable-refinement soundness.

`make -C verification/mutations actual` rebuilds the full, intermediate, and
reduced images for Fibonacci and symbolic substitution with `shake`, verifies
their regenerated digests, then runs structural edits and an added macro
observer through the experimental CLI. Mutated application bytes fail the
input pin check. This does not prove those observers unreachable. The Shen
derivation checks application identity separately from the shared deletion
bitmap. Swapping only the bitmap leaves identical bytes.
