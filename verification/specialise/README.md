# Checking specialised functions

ANVIL can specialise an interpreter to a fixed program: it runs what it can
beforehand and leaves simpler code. This directory proves, for one function at
a time, that the simpler code does what the original did. The proof is checked
by ANVIL's HOL kernel, so the specialiser need not be trusted.

```sh
verification/specialise/check.sh /path/to/ANVIL /tmp/new-directory
```

This takes about half a minute on four cores. It proves six functions, one of
which is `fast-pipeline` from ANVIL's Futamura example. It refuses six altered
results. One of them is what ANVIL used to produce: a `cond` test that prints
was dropped because both branches were the same. It ends with
`CHECKED 6 functions`.

## What is proved

Let `fns` be the functions of a system and `f` one of them. Replace the body of
`f` by its specialised body. Then for every expression, environment and state:

- if a run ends in one system, it ends in the other with the same result;
- the final state is the same too. That covers output, globals and errors.

A run that ends may need a different number of nested calls in the other system,
and the theorem bounds that number. The general theorem is `replace` in
`replace.shen`. To use it, `check.shen` runs both bodies in the kernel on an
unknown argument, in both systems, and compares what they compute. Comparing in
both systems matters: otherwise a function could be replaced by one that only
calls itself.

## What is assumed

Each theorem lists its assumptions. They are:

- what `cons`, `hd`, `tl`, `cons?` and `=` do on lists and literals
  (`list-prims` in `run.shen`). Nothing is assumed of the other primitives
  except that they are functions of their arguments and the state;
- the definitions of the functions that the original calls;
- facts about particular numbers, such as `10 + 2 = 12`. These are worked out
  outside the kernel and printed.

`example.shen` gives a small port that meets the assumptions on lists, and two
of the facts about numbers.

Three things are trusted and not proved: that `../closed/anvil/model.shen`
describes KLambda, that `bundle.py` and `../closed/programs.py` translate it
correctly, and the compiler that turns the specialised code into a program.

## Limits

- Only functions of one parameter.
- No loops. Every call in the original must be run to its end beforehand, and
  in at most 16 nested calls. `run-loop` from the same example leaves a loop
  with an unknown bound, so it is not supported.
- The two bodies must do the same primitive operations in the same order.
  `(+ 5 X)` and `(+ X 5)` are not taken to be the same.

A refusal therefore means "not shown", not always "wrong".

| File | Contents |
| --- | --- |
| `replace.shen` | The theorem about replacing a function |
| `run.shen` | Runs a function in the model with an unknown argument |
| `check.shen` | Proves the theorem for one function |
| `bundle.py` | Translates what `anvil forge --buri-bundle` writes |
| `examples.shen` | Small interpreters to specialise |
| `example.shen`, `audit.shen` | A port that meets the assumptions, and the axioms |
