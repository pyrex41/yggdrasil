# The closed profile, proved in HOL4

`closed_profile` in [closedScript.sml](closedScript.sml) says that an accepted
program runs the same as a slice and with the full kernel: same input read,
same output, same result or uncaught error, and neither runs forever unless
both do. It also says that neither run ever needs a function, variable or
global that is missing. The [paper](../../research/closed-profile/paper.pdf)
explains the idea.

```sh
verification/closed/check.sh /path/to/HOL/bin/Holmake ./yggdrasil /tmp/new-directory
```

This needs HOL4 Kananaskis-14 and takes about two minutes. It proves the
theorem, then shakes the repository's 22 accepted programs and has HOL4 run
the rules on each slice beside the unmodified kernel's own definitions. It
ends with `CHECKED 22 programs`.

| File | Contents |
| --- | --- |
| `closedModelScript.sml` | KLambda, how it runs, and the rules |
| `closedScript.sml` | The theorem |
| `closedCheckScript.sml` | The rules as a program HOL4 can run, proved correct |
| `programs.py` | Translates slices to HOL4 |
| `closedExampleScript.sml` | A small concrete port, two programs run on it, six bad slices refused, and an audit for unproved steps |

[anvil/](anvil/README.md) has the same proof in a HOL kernel written in Shen.
It needs no HOL4. [ANVIL](https://github.com/pyrex41/ANVIL/blob/main/docs/forge-proofs.md)'s
`forge` uses the same model to prove the functions it specialises.

## What is assumed

- **The port.** Primitives are the same function of their arguments and the
  outside world in both runs. Allowed ones do not invent function names,
  `absvector?` is false of every value these programs can make, and `str` does
  not fail. Arguments are evaluated left to right.
- **The start.** Both runs agree on the four constants and the program's
  globals, and a type signature changes neither.
- **What is excluded.** The theorem is silent about a full run that prompts
  after a failed match in the kernel, or in which a primitive does something
  marked `Out`, such as printing a procedure. Memory is unlimited.
- **The translation.** `programs.py` is trusted to read KLambda as the port
  does. It writes `and`, `or` and `cond` as `if`.

## What is not proved

- The checker in `checker/closed.shen` is not verified. Each slice listed
  above is checked again in HOL4. Other programs have only the Shen checker.
- Shen's compiler, the port, its machine code, and the kernel's initialiser.
- Anything about programs the profile refuses.
