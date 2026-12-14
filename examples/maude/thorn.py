"""Inline single-use, nullary constructors in four closed THORN fixtures."""
from pathlib import Path
import re
import sys
import maude


def inline(source):
    # These are complete, isolated programs. No external caller, redefinition
    # or reflection can observe the removed names. Reject other grammars.
    names, leaves, pending, output = [], [], [], []
    module = maude.getModule("THORN-INLINE")

    def encode(form):
        if re.fullmatch(r"\([a-zA-Z]+\)", form):
            return f"use({names.index(form[1:-1])})"
        for kl, op in [("kb->", "db"), ("<-kb", "ask")]:
            if form.startswith("(" + kl + " ") and form.endswith(")"):
                return f"{op}({encode(form[len(kl)+2:-1])})"
        pair = re.fullmatch(r"\(append (\(\w+\)) (\(\w+\))\)", form)
        if pair:
            return f"join({encode(pair[1])},{encode(pair[2])})"
        # Only literal cons trees can be opaque. No calls or variables.
        tokens = iter(re.findall(r'\(|\)|"[^"]*"|[^\s()"]+', form))

        def literal():
            head = next(tokens)
            if head == "(":
                op = next(tokens)
                if op == ")":
                    return
                if op == "cons":
                    literal()
                    literal()
                    if next(tokens) == ")":
                        return
            elif head != ")" and not head[0].isupper():
                return
            raise ValueError("non-literal argument")

        literal()
        if next(tokens, None) is not None:
            raise ValueError("extra tokens")
        leaves.append(form)
        return f"data({len(leaves)-1})"

    def render(term):
        op, args = str(term.symbol()), list(term.arguments())
        if op == "data":
            return leaves[int(str(args[0]))]
        name = {"db": "kb->", "ask": "<-kb", "join": "append"}[op]
        return "(" + name + " " + " ".join(map(render, args)) + ")"

    for form in source.splitlines():
        if not form.strip():
            continue
        if not pending and re.fullmatch(r"\((thorn\.defaults|thorn\.(depth|complex) \d+|set thorn\.\*[^ ]+ (true|\d+))\)", form):
            output.append(form)
            continue
        definition = re.fullmatch(r"\(defun ([a-zA-Z]+) \(\) (.*)\)", form)
        if definition:
            name = definition[1]
            if name in names or source.count(f"({name})") != 1:
                raise ValueError("expected a unique single-use definition")
            body = encode(definition[2])
            pending.append((len(names), body))
            names.append(name)
            continue
        code = encode(form)
        for i, body in reversed(pending):
            code = f"bind({i},{body},{code})"
        term = module.parseTerm(code)
        if term is None:
            raise ValueError("invalid term")
        term.reduce()
        if str(term.symbol()) not in ("ask", "db"):
            raise ValueError("unhandled constructor")
        output.append(render(term))
        pending.clear()
    if pending or not names:
        raise ValueError("expected constructor rewrites")
    return "\n".join(output) + "\n", names


if __name__ == "__main__":
    src, dest = map(Path, sys.argv[1:])
    maude.init()
    if not maude.load(str(Path(__file__).with_name("thorn.maude"))):
        raise SystemExit("cannot load thorn.maude")
    result, names = inline(src.read_text())
    with dest.open("x") as out:
        out.write(result)
    print("inlined", *names)
