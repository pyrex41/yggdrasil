# The closed profile, proved in Shen

The theorem in [../closedScript.sml](../closedScript.sml), proved again in the
HOL kernel of [ANVIL](https://github.com/pyrex41/ANVIL), which is written in
Shen. What it says, and what it assumes of the port and the translation, is in
[../README.md](../README.md).

```sh
verification/closed/anvil/check.sh /path/to/ANVIL ./yggdrasil /tmp/new-directory
```

This takes about a minute on four cores. It proves the theorem, derives an
instance of it for each of the repository's 22 accepted programs, runs `hello`
in the model with and without the kernel, and refuses ten bad slices. It ends
with `CHECKED 22 programs`. ANVIL must have `tools/hol-data.shen`, and its
dependencies must be built (`make test-hol` does that).

| File | Contents |
| --- | --- |
| `model.shen` | KLambda, how it runs, and the rules |
| `proof.shen` | `closed-profile`, and `one-answer`: two bounds that let a run end give the same answer |
| `strings.shen` | Constants for the strings of a program, also used by [../../specialise](../../specialise/README.md) |
| `check.shen` | The rules as derived rules, and `passed`, the theorem for a program |
| `derive.shen` | Builds the derivation for a program |
| `programs.py` | Translates slices, using `../programs.py` to read them |
| `example.shen`, `refused.shen`, `audit.shen` | A concrete port and a run, bad slices, the axioms |

## Differences from the HOL4 version

- HOL4 recurses on the bound and the expression together. Here `ev` recurses on
  the expression and is given what to do one call further down, and `eval`
  recurses on the bound.
- HOL4 proves a checker correct and runs it. Here `derive.shen` builds a proof
  for each program, so it need not be trusted or proved.
- The example port is smaller. It runs `hello` only, where HOL4's also runs
  `partial`.
- The axioms are `eta`, `select` and `infinity`, as in HOL Light.

ANVIL's kernel runs inside Shen, where any code can redefine any function. It
guards against mistakes in these files, not against malice.
