"""Rewrite only the small KLambda subset emitted for branches.shen."""
import re
import sys
from pathlib import Path

import maude


def rewrite(source):
    module = maude.getModule("BRANCHES")
    # Keep source names and arithmetic outside the Maude parser.
    leaves = []

    def encode(text):
        if text in ("true", "false"):
            return "yes" if text == "true" else "no"
        leaves.append(text)
        return f"leaf({len(leaves) - 1})"

    def render(term):
        name = str(term.symbol())
        args = list(term.arguments())
        if name == "leaf":
            return leaves[int(str(args[0]))]
        if name == "branch":
            return "(if " + " ".join(map(render, args)) + ")"
        return {"yes": "true", "no": "false"}[name]

    # Accept whole function definitions only. An unmatched string,
    # comment, binding or top-level expression rejects the entire input.
    atom = r"(?:[a-z]+|V[0-9]+|[01])"
    expr = rf"({atom}|\([<=/] {atom} {atom}\))"
    form = re.compile(rf"\(defun ([a-z]+) \((V[0-9]+)\) "
                      rf"\(if \(if {expr} (false) (true)\) {expr} {expr}\)\)")
    output = []
    for line in source.split("\n"):
        if not line.strip():
            continue
        match = form.fullmatch(line)
        if not match:
            raise ValueError("expected the branches.shen export")
        fn, arg, *parts = match.groups()
        p, f, t, a, b = map(encode, parts)
        term = module.parseTerm(f"branch(branch({p},{f},{t}),{a},{b})")
        if term is None:
            raise ValueError(f"Maude could not parse the conditional in {fn}")
        term.reduce()
        body = render(term)
        if body != f"(if {parts[0]} {parts[4]} {parts[3]})":
            raise ValueError("unexpected rewrite")
        output.append(f"(defun {fn} ({arg}) {body})")
    if not output:
        raise ValueError("empty export")
    return "\n".join(output) + "\n"


if __name__ == "__main__":
    src, dest = map(Path, sys.argv[1:])
    maude.init()
    if not maude.load(str(Path(__file__).with_name("branches.maude"))):
        raise SystemExit("cannot load branches.maude")
    result = rewrite(src.read_text())
    with dest.open("x") as out:
        out.write(result)
