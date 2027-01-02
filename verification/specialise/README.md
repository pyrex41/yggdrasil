# Checking specialised functions

ANVIL can specialise an interpreter to a fixed program: it runs what it can
beforehand and leaves simpler code. This directory proves, for one function at
a time, that the simpler code does what the original did. The proof is checked
by ANVIL's HOL kernel, so the specialiser need not be trusted.

```sh
verification/specialise/check.sh /path/to/ANVIL /tmp/new-directory
```

This takes about 40 seconds on four cores. It proves ten functions, among them
`fast-pipeline` and `run-loop` from ANVIL's Futamura example. Four of the ten
keep a loop whose length depends on the input. It refuses thirteen altered
results. One of them is what ANVIL used to produce: a `cond` test that prints
was dropped because both branches were the same. It ends with
`CHECKED 10 functions`.

## What is proved

Let `fns` be the functions of a system and `f` one of them. Replace the body of
`f` by its specialised body. Then every expression, in every environment and
state, has the same answer in both systems. The answer is the result and the
final state, which covers output, globals and errors, or that the run never
ends. This is the theorem `replace` in `replace.shen`.

To use it, one has to show that each body gives every answer the other gives.
`match.shen` runs both on an unknown argument, side by side, and checks that
they do the same things in the same order. A loop is handled by induction on
the number of calls. What a loop stands for, such as "`exec-loop_spec` of `A`
and `N` is `exec-loop` of these instructions, `A` and `N`", comes from ANVIL's
certificate. That is only a suggestion: if it is wrong, the proof fails.

The new body is run among the new functions, and the old one among the old.
Otherwise a function could be replaced by one that only calls itself.

## What is assumed

Each theorem lists its assumptions. They are:

- what `cons`, `hd`, `tl`, `cons?` and `=` do on lists and literals
  (`list-prims` in `run.shen`). Nothing is assumed of the other primitives
  except that they are functions of their arguments and the state;
- the definitions of the functions that the two bodies call. The loops that
  ANVIL adds are among them, so they are taken to be in the system already
  when `f` is replaced. That adding them changes nothing is not proved;
- facts about particular numbers, such as `10 + 2 = 12`. These are worked out
  outside the kernel and printed.

`example.shen` gives a small port that meets the assumptions on lists, and two
of the facts about numbers.

Three things are trusted and not proved: that `../closed/anvil/model.shen`
describes KLambda, that `bundle.py` and `../closed/programs.py` translate it
correctly, and the compiler that turns the specialised code into a program.

## Limits

- Only functions of one parameter. The loops may have more.
- At most 64 calls are followed on a path before a loop is reached.
- The two bodies must do the same primitive operations in the same order.
  `(+ 5 X)` and `(+ X 5)` are not taken to be the same.
- Functions are replaced one at a time.

A refusal therefore means "not shown", not always "wrong".

| File | Contents |
| --- | --- |
| `answer.shen` | The answer of a run without a bound on its calls |
| `replace.shen` | The theorem about replacing a function |
| `run.shen` | Runs a function in the model with an unknown argument |
| `match.shen` | Shows that one run gives the answers of another |
| `check.shen` | Proves the theorem for one function |
| `bundle.py` | Translates what `anvil forge --buri-bundle` writes |
| `examples.shen` | Small interpreters to specialise |
| `example.shen`, `audit.shen` | A port that meets the assumptions, and the axioms |
