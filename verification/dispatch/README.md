# Computed dispatch inventory

`analyze.py` decodes the exact kernel and application bytes and records every
call whose operator is an expression rather than a symbol.  Records include
the caller, byte offset, arity and an explicit `<computed>` operator marker.
The optional reduced artifact comparison reports retained and disappeared
sites.  A disappeared site is an obligation, not proof that the site is
unreachable.  The tool therefore emits `UNKNOWN` whenever computed dispatch
exists and never promotes syntactic inventory to semantic preservation.

Run `make check` for the focused positive and deletion tests.
