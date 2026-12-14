# Rewriting a portable Shen program with Maude

This optional experiment runs after `yggdrasil shake`. The normal Go build,
the exported kernel and the Shen runtime have no Maude dependency.

Use the [pinned Shen/JIT checkout](../thorn/README.md) and build its
standard library and THORN images as shown there. Install the Python
binding into a separate environment from the Yggdrasil repository root.
Tested on macOS arm64 with CPython 3.9.6 and maude 1.5.0. Use the interpreter
that installed the wheel.

```sh
sh scripts/sync-kernel.sh
go build -o ./ygg .
work=$(mktemp -d)
python3 -m venv "$work/env"
"$work/env/bin/python" -m pip install maude==1.5.0
export YGGDRASIL_HOST="$PWD/../shen-jit-thorn/build/shen-jit"
PYTHON="$work/env/bin/python" sh examples/maude/check.sh
```

The script exports [three functions](branches.shen), rewrites their user
KLambda into a separate file, and runs each version in a fresh Shen/JIT
process with its full kernel. It checks both outputs against the same
expected values. The manifest still describes the original export.

[The Maude equation](branches.maude) removes an inner Boolean inversion
by swapping the branches of the outer conditional. For example, with
variable names shortened, the reciprocal function goes from

```lisp
(if (if (= X 0) false true) (/ 1 X) zero)
```

to

```lisp
(if (= X 0) zero (/ 1 X))
```

The predicate is evaluated once and must still be Boolean. Only the
selected branch runs. The checks include a non-Boolean argument to
`choose`, a comparison around zero and a division skipped at zero.

[The adapter](rewrite.py) accepts a narrow subset of one-line definitions.
It passes opaque leaf numbers to Maude, checks each reduced term against
the expected branch swap and refuses unsupported forms before writing.
This illustrates an export-time transformation. It provides no general
equivalence proof or performance estimate.

## Optional THORN rewrite

[These equations](thorn.maude) inline single-use nullary constructors
in isolated exports of the bundled schubert, meaning, set and groups
problems. For example, Meaning constructs two axiom lists and appends
them. The rewrite substitutes their bodies into that append. Removing
definitions would be observable if a later caller used their names.
Use only these isolated fixtures and write the result to a new file.

The check below exports each fixture with the THORN host, performs
the rewrite and runs both files in separate directories. It verifies
the inference counts, unproved goals and all 15 proof files.

```sh
"$work/env/bin/python" -B examples/maude/check_thorn.py ../shen-jit-thorn ./ygg
```

This step is independent of the [THORN benchmark](../thorn/).
