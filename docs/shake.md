# How the shake works

## Stage 1 in one paragraph

A shake runs on a Shen host. The host's `bootstrap` compiler turns each user
file into KLambda, which is why the host must emit fully portable KL and why
`docs/targets.md` lists the eight ports verified to do so. The kernel's own
KLambda is read alongside it. The seed set is the symbols of the kernel's
initialisation forms (init.kl's `shen.initialise`, unfolded, below) plus the
symbols of the user KL: anything named in either is something the program
might call. From those seeds a worklist pass
walks the kernel call graph to fixpoint, and the reachable defuns are the
footprint; everything else is discarded. The graph counts a symbol as an edge
wherever it occurs in a body, not only in call position, because a bare symbol
in argument position gets applied by the callee: in `(map f xs)`, `f` is never
in call position and is called anyway. That over-approximates, which is the safe
direction. Why a worklist and not Warshall's transitive closure is
[`docs/reachability.md`](reachability.md); the rules as a Datalog program, and
the oracles that check the shake against them, are
[`docs/analysis-rules.md`](analysis-rules.md).

## The call-graph cache

Building the direct call graph is the one expensive pass: it walks every symbol
leaf of roughly 335 KB of KLambda. It is done once and cached as plain text in
`callgraph-cache-42.2.shen`, one line per defun, and reloaded on later shakes.
The current graph, on ShenOSKernel 42.2, is 726 defuns and 2,770 edges, about
four per node, which is very sparse. (On Tarver's S42 it was 686 and 2,583.)

Two properties of the cache are load-bearing.

It is a **derived** artifact and deliberately does not live under `KLambda/`. It
used to, and `main.go`'s `go:embed` then named the bare `KLambda` directory,
which sweeps up whatever is in the working tree including gitignored generated
files. The cache rode into the binary and into the hash that names the extracted
root, so the shaker's behaviour depended on untracked files present at
`go build` time. `main.go` now names `KLambda/*.kl` explicitly, and at the repo
root the cache matches no embed pattern at all.

Loading the cache also restores the `defp` marks. `called-fns` runs per shake
over the kernel's toplevel init forms to collect seeds, and consults `defp` to
decide whether a symbol is a kernel defun. Without the marks a cache-hit shake
seeds nothing from the init forms and silently under-shakes.

The cache is keyed by filename, and the loader validates only that the parse was
non-empty, so a cache that does not match the kernel loads fine. Freshness has
to be structural rather than checked: folding over the kernel as a bytelist in
Shen measured around 5 s per pass, against the 0.24 s the cache saves. The CLI's
extracted root is named for a hash of the embedded tree, so a cache written
inside one is by construction the cache for that kernel.

## The initialiser, unfolded

The kernel is the community ShenOSKernel 42.2 (see
[`KLambda/PROVENANCE.md`](../KLambda/PROVENANCE.md)). Every `.kl` file holds
only defuns, and `init.kl` defines `shen.initialise` as a do-chain of three
zero-place helpers, `shen.initialise-environment`, `-lambda-forms` and
`-signedfuncs`, each itself a do-chain of the real work: about 45 global
`set`s, the arity table, the `shen` external-symbol list, one
`(shen.set-lambda-form-entry (cons F (lambda ...)))` per kernel function, and
one `(set shen.*sigf* (shen.assoc-> F Rule ...))` per typed kernel function.

The shake does not keep that initialiser as a defun. `kernel-code` *unfolds*
it: a do-chain becomes its forms, and a call `(F)` to a zero-place kernel
defun becomes `F`'s own unfolded body, recursively. The result is a flat list
of init forms in execution order, and `shen.initialise` and the three helpers
leave the kernel's defun set. Everything downstream works on that list: seeding
reads it, eval-stripping and `trim-top` rewrite and drop forms in it, the
init-order check and stage-4 pruning index it, the trace weaver instruments
it, and the survivors are written back as a synthesised
`(defun shen.initialise () ...)`. The two rewrites preserve evaluation order
exactly, so an unshaken build (`--no-shake`) does what the kernel's own
initialiser does.

This is the same shape the shake had on Tarver's S42, where there was no
`shen.initialise` and the init forms really were toplevel forms interleaved
through `declarations.kl` and `types.kl`; there it collected them, here it
unfolds them. A kernel with no `shen.initialise` is refused by name.

## The shake universe

The kernel the shake draws from is seventeen of the release's 23 KLambda
files: the fifteen core files, `dict.kl` and `init.kl` (726 defuns once the
initialiser is unfolded). The precompiled standard library `stlib.kl` and the
six extensions (`features`, `expand-dynamic`, `launcher`,
`programmable-pattern-matching`, `namespaces`, `type-annotations`) are
deliberately outside it and are not vendored. The stlib needs its own
`stlib.initialise` and is not carried uniformly by port runtimes; the
extensions act on the host at compile time (macros, source-form handlers, the
command line), so their effect is already in the user KL `bootstrap` emits.
The consequence is the one under Gotchas: a run-time call to a stlib or
extension function names a function the slice does not define.
[`KLambda/PROVENANCE.md`](../KLambda/PROVENANCE.md) records the decision.

## Tables masquerading as code

Several kernel constructs are syntactically calls but semantically data. Left
alone they drag nearly every public symbol into every footprint, so the graph
builder drops their edges:

| construct | why it is data |
|---|---|
| the arity table literal | pure name-and-number pairs |
| the package external-symbols registration | a name list handed to `put` |
| `(set shen.*special* ...)` and `shen.*extraspecial*` | name lists |
| a toplevel `(declare F Type)` | `F` is a table key and `Type` is data; declaring a function does not call it |
| `shen.assoc->` with a literal symbol key | the key is a key, not a callee |
| a lambda-form entry `(shen.set-lambda-form-entry (cons F (lambda ...)))` | a name-to-wrapper pair whose only callee is its own key |

The literals themselves survive; they are filtered to the footprint at write
time, so the emitted arity table and lambda-form entries carry only names the
slice kept. The lambda-form entries are filtered in every mode, not only an
eval-free one: an entry for a function the slice does not define is a dangling
reference, and a port that resolves calls statically will not compile it.

In an eval-capable program this subtraction is not sound, because the kernel can
turn a name in a data literal into a call at run time. The rule set says so
directly: a data-literal symbol is an edge exactly when the program is
eval-capable.

## Eval-stripping

`*eval-entry-points*` is the list of names that let a program evaluate code at
run time:

```
eval  eval-kl  load  tc  spy  track  step  it
read  read-from-string  lineread  input  input+  bootstrap
```

Three additional names select untrimmed tables. `external` and
`shen.external-symbols` can expose the export list. `*macros*` can expose
the registry. These programs keep an eval-capable runtime even when the
application never calls eval. A declared data reader that also mentions a
table observer is refused to avoid silently enabling evaluation.

When none of these names occurs, the shake takes the eval-free path. It
drops the `*macros*` registration, drops the kernel's type-signature
registrations (the `(set shen.*sigf* (shen.assoc-> ...))` init forms, which
only the typechecker reads), and replaces `shen.f-error`'s interactive track
prompt with a plain `simple-error`. With those gone the macro expander, the
typechecker, the reader and `eval` itself are no longer reachable and fall
away.

The 42.2 lambda-form table needs no stripping. S42 built its lambda table with
`eval-kl` at boot (`shen.build-lambda-table`), which would have made every
program eval-capable, so the shake used to replace it with a literal of its
own; 42.2 writes the eta-wrappers as literals already.

Detection is a syntactic membership test, so it over-approximates, and it
over-approximates in the safe direction: a stray symbol named `eval` that is
never applied keeps the whole machinery. Computed names can escape this scan. The ordinary shake warns about some
such cases and may still produce a program that fails at run time.

The size difference is the point. An eval-free program shakes to roughly 80 to
100 kernel defuns, an eval-capable one to around 575. `tests/fib.shen` is 81
defuns and 19 KB of KL; `tests/metaeval.shen` is 577, both counts including the
synthesised `shen.initialise`. (On S42 they were 54 / 13 KB and 551. The floor
rose by about 25 defuns because 42.2's `*property-vector*` is a `shen.dict`, so
`put`/`get` bring the dict and `hash` code with them.)

Each port supplies its own runtime `eval-kl` for the eval-capable case: the lisp
builder stages shen-cl's precompiled `compiled/compiler.lsp` when the manifest
says `needs-eval=true`, and ShenScript requires `--linked`, its self-contained
mode refusing an eval-capable manifest. [`docs/eval-free-cli.md`](eval-free-cli.md)
covers the other half of this: how a program that reads stdin can stay eval-free
by reading bytes rather than S-expressions, since `read` is an eval entry point,
and the two traps that catches people.

There is a third mode, **read-data**, for a program that declares with a
toplevel `(set yggdrasil.*read-data* true)` that what it reads is data and
mentions no eval entry point but `read`, `read-from-string` and `lineread`.
It strips like the eval-free mode but keeps the macro table, replaces the
five kernel functions through which the kernel's reader itself evaluates
(`shen.unpackage`, `shen.process-def`, `shen.process-synonyms`,
`shen.process-datatype`, `shen.update-lambdatable`) with named errors, and
keeps the arity table and the `shen` external-symbol list whole but for
`eval-kl`, because the reader reads them. What it promises and how that is
tested is in [`docs/eval-free-cli.md`](eval-free-cli.md#reading-s-expressions-as-data).

## Multi-file programs

A program can be more than one file. The entry file names the others the
way a Shen user already would, with `(load "file.shen")` at its head:

```shen
(load "lib/tla.shen")
(load "lib/election.shen")

(tla.report (tla.check (election.init) (fn election.next) [...]))
```

The shake hoists each **leading** toplevel `(load S)` whose `S` is a literal
string: the loaded file becomes a user file of its own, ahead of the file
that loaded it, recursively and in load order, and the `load` form leaves
the KL. `OUTDIR` then holds one `.kl` per file and the manifest one `user=`
line per file, which is the multi-file shape every builder already runs.
Hoisting is what keeps such a program eval-free: `load` is an eval entry
point, and a hoisted load is no longer in the KL for the eval test to see.
`tests/tla-election.shen` is the fixture: three files, `needs-eval=false`,
gated on every target with a golden.

What is and is not hoisted:

- A relative path resolves against the directory of the file that loads it,
  not the host's `*home-directory*`, so the shake does not depend on the
  working directory it runs from.
- A `load` after any other toplevel form, or with a computed path, is left
  alone. It stays in the KL and makes the program eval-capable, as it always
  did: where it sits among the other forms is an ordering the shake would
  otherwise have to prove it preserves.
- A file reached twice (a diamond, or a cycle) is refused with
  `yggdrasil-shake: FAIL load loaded-twice` / `FAIL load cycle`. The host
  would load it twice, or forever; the shake emits each file once, and
  would silently differ.
- Two files with the same basename are refused with `FAIL load same-basename`,
  since their `.kl` files would overwrite each other in `OUTDIR`.

One behaviour is deliberately not reproduced: on a host, `(load F)` echoes
each form's value and a `run time:` line. The artifact runs `F`'s forms and
prints only what they print.

Concatenating the files by hand still works and shakes to the same slice;
hoisting just makes it unnecessary.

## Type declarations

`(declare F Type)` is build-time-only, like `(datatype ...)`, and an eval-free
program drops it.

A signature is read by the typechecker and by nothing else. Stage 1 never runs
the typechecker (`bootstrap` is `read-file` plus `shen->kl-h`, purely
syntactic), so a signature in the emitted KL could only serve a typechecker
running *inside* the artifact, which needs the compiler. Keeping it is worse
than dead weight: the kernel's `declare` calls `eval-kl` directly, so a single
retained signature drags in the typechecker, the prolog engine and `eval`, flips
`needs-eval` to true, and disqualifies `--web` outright.

Eval-capable programs keep their signatures, since they can load and typecheck
code at run time. `(tc +)` is itself an eval entry point, so a program that
actually turns the typechecker on is never eval-free and never stripped. Nothing
else changes: a program with declares shakes to the same KL as the same program
without them.

## The manifest keys

Both manifests (`yggdrasil.manifest.txt` as `key=value`, `yggdrasil.manifest` as
s-expressions) carry the same facts. Builders must ignore keys they do not
recognise, which is what makes every key below contract-safe to add.

| key | meaning |
|---|---|
| `kernel-version=` | the vendored kernel the slice was shaken from, the stage-1 host's `(version)`: `43.7` or `43.9` (see [versions.md](versions.md)). Older manifests carry older strings; the CLI never reads it on `build` unless `--kernel` asks, and a port builder only warns about one it is not certified for |
| `reaches=` / `cannot-reach=` | the artifact's effectful capabilities over `{eval, read, write, file, clock}`, derived from the emitted primitive set. `cannot-reach=eval` is a static, certifiable "this program can never evaluate code at run time" |
| `needs-eval=` | whether `eval-kl` survived into the slice. The eval-strip and the capability report stay in lock-step because both read the same primitive set |
| `init-order=` | `checked` or `checked-weak`, see below |
| `computed-names=` | `none`, or a comma-separated list of the user defuns (or `top` for a file's toplevel forms) that contain an `intern`, a dynamic `fn` or `arity` query, or a `(value X)` / `(set X _)` whose `X` is not a literal symbol |
| `pruned-init=` | how many toplevel forms the synthesised initialiser dropped as dead |
| `read-data=true` | written only for a read-data shake (above): the reader is in the slice, `eval` is not, and a read that would evaluate raises a named error |
| `shaken=false` | written only by `--no-shake`; its absence means the ordinary shaken slice |
| `traced=true`, `trace-file=` | written only by `--trace` |

`init-order` describes a static scan of the emitted boot sequence. It does
not establish successful initialization.

- **`checked`** means the scan found no weakly justified reads. A direct
  writer is a literal assignment, possibly inside a strict `do` or `let`.
- **`checked-weak`** includes conditional writes, writes in the same form,
  writes through calls and potentially delayed reads lacking a direct prior
  writer. The scan includes reads inside mentioned user helpers one level
  deep. It cannot resolve arbitrary indirect calls or prove that a thunk runs.

A program that violates the rule outright is refused with no artifacts written.
The check runs before anything is written, which is what makes the Go driver's
"missing or empty `kernel.kl` means failure" contract sound.

For a nonliteral target of `fn` or `arity`, the ordinary exporter seeds all
kernel definitions, keeps registration tables and disables initializer pruning.
This includes variables obtained from the export list without interning.
Strict extraction refuses unresolved targets. The remaining warnings about
interning and computed globals are diagnostic. A clean scan cannot establish
absence of reflection. Possible initialization reads follow user calls through
recursive groups. A potential write does not count as a guaranteed setter.

## `--prune-init` and `port_reads`

`pruned-init=` is `0` unless you pass `--prune-init` to `shake`, `build` or
`run`. It is off by default, because pruning changes the bytes of `kernel.kl`,
and pruning against a `port_reads` list nobody has checked can drop a
`(set V Lit)` that the port's runtime reads natively.

A global counts as live when a reachable kernel defun reads it, when a kept
toplevel form reads it, when its name occurs anywhere in your program, or when
**the port's own runtime** reads it natively. shen-go's native `arity` and
`fn` read `*property-vector*` from Go (on 42.x `fn` finds the lambda form in
the property vector; the S42-era `shen.*lambdatable*` is gone), and its `open`
resolves paths through `*home-directory*`. That last category is
per-backend data, so it lives in [`builders.json`](../builders.json) next to the
backend as a `"port_reads"` array, with a `"port_reads_source"` naming the
runtime lines it was read off and a `"port_reads_checked_by"` naming the test
that fails when it drifts.

Today only `go` declares one. Every other target inherits the `_default` block,
whose value is the literal string **`"unknown"`**. That block once held a
35-name conservative guess, which every unmeasured target inherited, so "nobody
looked" and "somebody measured this" reached every consumer in the same shape.
`yggdrasil contract --target T` now prints `port_reads  unknown` for such a
target, with the source saying why and a line saying what it costs.

There are two refusals, and both name what the union is over and what it says
nothing about:

- **`--prune-init --target T`** where `T` resolves to unknown, or whose declared
  list has no `port_reads_checked_by`, is refused by name.
- **`--prune-init` with no `--target`** is refused while any target is unknown.
  The union it would prune against is over the targets that *have* declared a
  list (today `go` alone), so it is sound for those and for no one else, and a
  no-target slice is by definition one that may be built for a port nobody
  checked.

`--target go` uses go's own list, the only measured one, and is the only
invocation the flag accepts unasked. `--prune-init-unverified` prunes against
the union anyway and takes a warning.

### Only `(set V Lit)` is ever dropped

The pruner drops a toplevel form only when it is exactly `(set V Lit)` for a
literal symbol `V` and an atomic `Lit` (including the empty list), and the rules
found that global dead. A form whose value is a call, such as
`(set *property-vector* (vector 20000))`, is an effect in its own right and
stays however dead its global is.

## Gotchas

- Shen's `read-file` is **not a data reader**. It applies the currying transform
  to paren applications and turns `[a b c]` into cons ASTs. `.kl` files survive
  it because the symbol walk does not care about tree shape, but anything else,
  the call-graph cache included, has to be written and parsed as plain text.
- The stlib is **outside the shake universe** (it is not vendored, and port
  runtimes do not uniformly carry it), so `mapc`, `filter`,
  `remove-duplicates` and `copy-file` may not exist at run time.
  `yggdrasil.shen` carries its own `ygg.*` versions and uses those throughout.
  The host's stlib and extensions still work at COMPILE time (the shen-cl host
  loads them), so a program can use their macros; a run-time call to a stlib
  or extension function names a function the slice does not define.
- Compiled KL carries **explicit property-table arguments**. The
  external-symbols registration, for instance, is a 5-element `put` node, not a
  4-element one. Pattern matches on KL shapes have to expect the extra
  argument.

## Where to go deeper

| | |
|---|---|
| [`docs/analysis-rules.md`](analysis-rules.md) | the facts and rules as a Datalog program, the runtime trace, the SCIP-contract inclusion check |
| [`docs/reachability.md`](reachability.md) | why a worklist replaced Warshall's closure, and why fancier algorithms lose on this graph |
| [`docs/eval-free-cli.md`](eval-free-cli.md) | keeping a program that reads stdin eval-free |
| [`docs/verification-guide.md`](verification-guide.md) | the whole justification, claim by claim, marked checked, evidence or assumed |
