# Spec: the closed profile

**Status**: proposed, not implemented (January 2027, kernel 43.9).
**In one line**: compile a pure Shen program to a small binary that contains
no Shen environment, or refuse and say why.

The ordinary shake asks what can be removed from a Shen image. This profile
asks whether a program needs the image at all. It is a separate mode. The
ordinary shake and `--strict` do not change.

## Contract

**Guarantee (goal, unproved).** If a program is accepted, its binary and the
same program under full Shen on the same port read the same input bytes and
write the same output bytes, and both finish normally, both fail, or both run
forever, except as listed under [Known differences](#known-differences).

**Refusal.** Exit nonzero, write no artifacts, and report every reason as
`REFUSED <function or top>: <rule>: <offending name>`. There are no warnings:
anything the checker does not recognise is refused. No flag overrides it.

## What is assumed

| Area | Assumption |
|---|---|
| Source | One file. Names are unique and do not redefine a kernel function or primitive. |
| Build | The build host and the program's own macros are trusted. Macros expand at build time only. |
| Start | No `shen.initialise`. Four constants exist: `*stinput*`, `*stoutput*`, `*hush*` = false, `*maximum-print-sequence-size*` = 20. |
| Run | One thread. Input is bytes from standard input. Output is standard output. No files, clock or network. |
| Order | Top-level forms run in source order. Nothing is reordered, so there is no order to search for. |
| Port | The port supplies a fixed prelude (for Common Lisp, the case-sensitive readtable) and correct primitives. Both are outside the guarantee. |

## What is accepted

The rules apply to the compiled KLambda, and equally to every kernel function
it pulls in.

1. **Forms**: `defun`, `if`, `cond`, `and`, `or`, `let`, `lambda`, `freeze`,
   `thaw`, `do`, `trap-error`, and top-level expressions.
2. **Named calls**: to a program function, an allowed primitive or an
   accepted kernel function, with exactly its number of arguments. The
   compiler already expands `(+ 1)` and `(fn inc)` into lambdas.
3. **Value calls**: any expression may be applied to one argument, as in
   `(F X)`. The compiler curries `(F X Y)` into this form.
4. **Symbols as data**: allowed unless the symbol names a program function,
   kernel function or primitive.
5. **Primitives**: arithmetic and comparison, `=`, `cons` `hd` `tl` `cons?`,
   `number?` `string?`, `cn` `pos` `tlstr` `str` `string->n` `n->string`,
   `simple-error` `error-to-string`, `read-byte` `write-byte` `stinput`
   `stoutput`.

Rule 4 is what makes rule 3 safe. Full Shen treats a symbol in call position
as a function name. With no way to create a symbol at run time, and no
function name present as data, a value call can only reach a closure or fail.
So every function the binary can call is named in its code.

## What is refused

| Refused | Why | Instead |
|---|---|---|
| `eval`, `load`, `tc`, `read`, `input`, `lineread` | needs the compiler at run time | parse bytes |
| `intern`, `concat`, `gensym`, computed `fn` | makes names at run time | a `cond` over known names |
| a bare function name, `(map inc L)` | a lookup by name | `(map (fn inc) L)` |
| `set`, `value`, `put`, `get` | needs the ordering analysis | pass state as arguments |
| vectors, tuples, dictionaries | mutable, and their printer looks up functions by name | lists |
| Prolog, and macros expected at run time | need the environment | the ordinary shake |
| files, clock, kernel metadata | outside the model | the ordinary shake |

## Known differences

- **Pattern-match failure** raises a plain error. Full Shen's handler can
  prompt to track the function, which needs the reader and `eval`.
- **Printing or comparing a procedure** cannot be refused without types. The
  profile printer must raise an error, and `=` on procedures is outside the
  guarantee.
- **Error text** produced by a port's own primitives, and exhaustion of
  memory or stack, are outside the guarantee.

Typechecking stays optional (`--typecheck`), since untyped pure Shen is valid.

## Runtime

Three kernel definitions are replaced and each replacement needs its own
equivalence argument: `shen.f-error` (plain error), `pr` (byte writer) and
the `shen.arg->str` printer (no vector branch, error on procedures).
Everything else is copied unchanged. Selection is one worklist traversal,
O(V + E). [Warshall's closure does not help](reachability.md).

## Evidence so far

A throwaway model of these rules was run over the KLambda exported from the
fixtures in `tests/`. Nothing has been built or executed in this profile.

- **8 of 28 accepted**: `fib`, `hello`, `joy-sum`, `partial`, `stdin-sum`,
  `typed-bad`, `typed-ok`, `typed-unsigned`. `typed-bad` is ill-typed but
  pure. `init-order-bad` is already refused by the ordinary shake.
- **Size**: `fib` needs 10 kernel functions, about 1.4 KB in their original
  form, against 19.5 KB from the ordinary shake.

## Done when

1. The checker gives the expected verdict, with its reason, on every fixture,
   plus one small fixture per refusal row.
2. Each accepted fixture matches full Shen on at least two ports, on success
   and failure, with input supplied where it is read.
3. Extraction time is measured against program size.
4. The guarantee is stated and proved for the KLambda subset above, with the
   port and build host listed as trusted.

**Next, in order**: top-level `set` of literal globals, immutable tuples,
multiple files. Each is added only with its own rule, fixtures and proof.
