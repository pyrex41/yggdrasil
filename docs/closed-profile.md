# Spec: the closed profile

**Status**: experimental (January 2027, kernel 43.9). The guarantee below is
tested, and proved in HOL4 for a model of KLambda.
**In one line**: compile a pure Shen program to a small binary that contains
no Shen environment, or refuse and say why.

The ordinary shake asks what can be removed from a Shen image. This profile
asks whether a program needs the image at all. It is a separate mode. The
ordinary shake and `--strict` do not change.

```sh
yggdrasil check --closed PROG          # the verdict only
yggdrasil shake --closed PROG OUTDIR   # and the slice, if accepted
```

The slice has the [usual layout](targets.md), so a port's existing builder
compiles it.

## Contract

**Guarantee ([proved in HOL4](../verification/closed/README.md) for a model of
KLambda, explained in the [paper](../research/closed-profile/paper.pdf)).** If a program is accepted, its binary and the
same program under full Shen on the same port (the kernel alone, without
libraries or port extensions) read the same input bytes and
write the same output bytes, and both finish normally, both fail, or both run
forever, except as listed under [Known differences](#known-differences).

**Refusal.** Exit nonzero, write no artifacts, and report every reason as
`REFUSED <function or top>: <rule>: <offending name>`. There are no warnings:
anything the checker does not recognise is refused. No flag overrides it.

Both commands exit 0 on acceptance and 1 on refusal. They exit 2 when the
program does not compile to KLambda, so there is no verdict.

## What is assumed

| Area | Assumption |
|---|---|
| Source | One file. Names are unique, and are not kernel functions, primitives or names the kernel reserves. |
| Build | The build host and the program's own macros are trusted. Macros expand at build time only, and come before all other code. |
| Start | The kernel's initialiser is gone. Four constants exist: `*stinput*`, `*stoutput*`, `*hush*` = false, `*maximum-print-sequence-size*` = 20. |
| Run | One thread. Input is bytes from standard input. Output is standard output. No files, clock or network. |
| Order | Top-level forms run in source order. Nothing is reordered, so there is no order to search for. An expression cannot lead to a function defined, or a global assigned, below it. |
| Port | The port supplies a fixed prelude (for Common Lisp, the case-sensitive readtable) and correct primitives. Both are outside the guarantee. |

## What is accepted

The rules apply to the compiled KLambda, and equally to every kernel function
it pulls in.

1. **Forms**: `defun`, `if`, `cond`, `and`, `or`, `let`, `lambda`, `freeze`,
   `trap-error`, and top-level expressions.
2. **Named calls**: to a program function, an allowed primitive or an
   accepted kernel function, with exactly its number of arguments. The
   compiler already expands `(+ 1)` and `(fn inc)` into lambdas.
3. **Value calls**: any expression may be applied to one argument, as in
   `(F X)`. The compiler curries `(F X Y)` into this form.
4. **Symbols as data**: allowed unless the symbol names a program function,
   kernel function or primitive.
5. **Primitives**: arithmetic and comparison, `=`, `cons` `hd` `tl` `cons?`,
   `number?` `string?`, `cn` `pos` `tlstr` `str` `string->n` `n->string`,
   `simple-error` `error-to-string`, `read-byte` `write-byte`
   `write-string` `char-stream?`. `value` may read the four constants.
6. **Signatures**: `{number --> number}`, or one `(declare f [number -->
   number])` for a function of the program. They are dropped. Written as
   `(declare f (number --> number))` the type is a call, which fails in full
   Shen too.
7. **Assignments**: `(set *name* Expression)` and `(value *name*)`, anywhere.
   The name is written out. It is not a function's, a global the kernel or a
   port uses, or anything starting `shen`. Each name needs an assignment that
   is a whole top-level form, before any expression that can lead to a read of
   it. So no accepted program stops for want of a value.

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
| a global assigned only inside functions | it may be read before it is set | assign it at the top level first |
| `put`, `get` | keep a dictionary, which is a vector | an association list in a global |
| `value` of a computed name | a lookup by name | a `cond` over known names |
| vectors, tuples, dictionaries | mutable, and their printer looks up functions by name | lists |
| Prolog, and macros expected at run time | need the environment | the ordinary shake |
| files, clock, kernel metadata | outside the model | the ordinary shake |

## Known differences

- **Pattern-match failure** raises a plain error. Full Shen's handler first
  prints a prompt to track the function and reads the answer from standard
  input, even if the program catches the error. In a compiled program this
  happens only for a failure inside a kernel function, such as `(map F 5)`.
  When the source is loaded it happens for the program's own functions too.
- **Printing or comparing a procedure**, stream or error object cannot be refused without types. What
  it gives depends on the port and can change between runs (shen-go prints an
  address), so it is outside the guarantee.
- **Order of arguments** is the port's choice, and assignments can make it
  visible, as input and output already could. shen-go and Shen/JIT both go left
  to right.
- **`hash` values** depend on the port. Stock Shen/JIT replaces the kernel's
  `hash`, and a slice built for it does not. Use them as keys, not as output.
- **Output from a macro** while it expands appears when the program is built.
- **Error text** produced by a port's own primitives, and exhaustion of
  memory or stack, are outside the guarantee.

Typechecking stays separate (`yggdrasil check PROG`), since untyped pure Shen is
valid.

## Runtime

Three kernel definitions are [replaced](../checker/closed-runtime.kl) and each
replacement needs its own equivalence argument: `shen.f-error` (plain error),
`shen.arg->str` (no vector branch) and `shen.atom->str` (no fallback name for
procedures). Every other definition is the pinned source, byte for byte.
`shen.initialise` is two assignments, for the constants a port does not supply.

The program is compiled by the kernel's own `bootstrap`, except that the text is
read and the result printed by native code, for speed. A test compares the
output with the unmodified compiler's, byte for byte. None of the ordinary shake
runs. Selection is one worklist traversal.
[Warshall's closure does not help](reachability.md).

## Evidence so far

The rules are in [checker/closed.shen](../checker/closed.shen) and the tests in
`closed_test.go`. These are finite observations, not a proof.

- **Verdicts**: 8 of the 28 programs in `tests/` are accepted: `fib`, `hello`,
  `init-order-ok`, `joy-sum`, `parity`, `partial`, `stdin-sum` and `typed-unsigned`. The other 20 are
  refused. `tests/closed/` has accepted programs and a small program for each
  kind of refusal, each stating the verdict it expects.
- **Execution**: [closed-ports.py](../scripts/closed-ports.py) builds each
  accepted program with the slice and with the whole kernel, on shen-go and on
  Shen/JIT, and also loads the source in stock Shen/JIT. All 22
  agree on output and on success or failure, apart from the tracking prompt.
- **Size**: `fib` needs 16 kernel functions, 1.8 KB of KLambda, against 19.5 KB
  from the ordinary shake. The executable is 0.4 MB on Shen/JIT (1.4 MB with the
  whole kernel) and 3.8 MB on shen-go (7.7 MB).
- **Time**: about 0.06 s for a small program, 0.15 s for 1,000 functions, 0.25 s
  for 2,000 and 0.4 s for 4,000. Starting up is most of the first figure and the
  kernel's compiler most of the last.

Comparing with a load of the source mattered. It found four programs the first
version accepted and full Shen rejects: a type written as a call, a call before
its definition, a reserved name, and a macro used before it is defined.

## Done when

1. ~~The checker gives the expected verdict, with its reason, on every
   fixture, plus one small fixture per refusal row.~~ Done.
2. ~~Each accepted fixture matches full Shen on at least two ports, on success
   and failure, with input supplied where it is read.~~ Done, on Linux x86-64.
3. ~~Extraction time is measured against program size.~~ Done.
4. The guarantee is stated and proved for the KLambda subset above, with the
   port and build host listed as trusted. Done for a model of
   KLambda in [HOL4](../verification/closed/README.md) and again in
   [Shen](../verification/closed/anvil/README.md). The checker itself is
   not verified.

**Next, in order**: immutable tuples, multiple files. Each is added only with its own rule, fixtures and proof.
