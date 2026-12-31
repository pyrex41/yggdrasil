# Environmental premises still requiring proof

The 31 name/arity bindings come from ../foundations/port.json. Each row
below is a required correspondence on reachable inputs, currently UNKNOWN.
The general premise for each pure operation is termination, no callbacks,
no external interaction, unchanged globals and heap except fresh results.
Out-of-domain behavior must be excluded by reachability or matched including
error payload, handler transfer, effects already performed and divergence.
No reachability proof here excludes those cases.

| Operations | Required representation and behavior |
|---|---|
| +, -, * | Two numeric operands. Match the mathematical result or prove exact host rounding and overflow behavior. |
| <, <=, >, >= | Two numbers. Match ordering and canonical Boolean results. |
| = | Two values. Match equality including symbols, cons structure, vectors, identity and cyclic traversal. |
| number?, string?, cons?, absvector? | One value. Match representation tests on all reachable tags. |
| cons, hd, tl | Construct a fresh pair from two values. Select the stored head or tail of a pair preserving references. |
| cn, pos, tlstr | Concatenate strings, select one indexed unit or drop the first unit. Prove nonempty and in-range preconditions and byte versus character agreement. |
| string->n, n->string | First unit of a nonempty string to code and valid code to string. Prove byte range and the hash callback binding. |
| intern, str | Preserve symbol identity for equal names, case distinctions, scalar spelling and any allocation or intern-table effects. |
| set, value | Write and return a value under a symbol or read its binding. Match unbound access, native globals and metadata aliases. |
| absvector, <-address, address-> | Allocate a fresh vector of valid length, read an in-range slot or update it and return the aliased vector. Match initialization and visible mutations. |
| char-stream?, write-byte, write-string | Match stream kind, valid byte or string and stream arguments, responses, ordering, partial writes, blocking and failure. |
| simple-error | Transfer a string error to the active handler or deliver matching uncaught failure and exit. Include callbacks and reentry. |

The portable contract supplies no automatic native dispatch guarantee.
Bare 0.24 source mapping checks names and arities only. Stock overrides
need separate validation of every affected operation, including dictionary
layout, printer routing, stream conversion and error handling. Dictionary
helpers are KLambda bodies in the current graph. A native replacement would
also have to respect aliases, insertion order, counts and callback behavior.
