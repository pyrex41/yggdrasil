#!/usr/bin/env python3
"""Write closed-profile slices as terms for check.shen and derive.shen.

usage: programs.py KERNEL_DIR OUT_DIR SLICE_DIR...

It reads KLambda with ../programs.py, so ANVIL and HOL4 check the same terms.
This translation is trusted.
"""
import pathlib
import re
import sys

sys.dont_write_bytecode = True
sys.path.insert(0, str(pathlib.Path(__file__).resolve().parent.parent))
import programs as hol4  # noqa: E402

NAMES = {"Lit": "quote", "LNum": "lnum", "LStr": "lstr", "LSym": "lsym",
         "LBool": "lbool", "LNil": "lnil", "Var": "local", "Prim": "prim",
         "Call": "call", "App": "appl", "Thaw": "thaw", "If": "ifte",
         "Let": "bind", "Lam": "lambda", "Freeze": "freeze", "Trap": "trap",
         "Set": "set", "Value": "global", "MatchFail": "match-fail",
         "T": "true", "F": "false"}
TOKEN = re.compile(r'"[^"]*"|[()\[\];]|[A-Za-z]+')


def string(text):
    """A Shen string with the bytes of a HOL4 one."""
    out = re.sub(r"\\(\d\d\d)", lambda m: "c#%d;" % int(m.group(1)), text[1:-1])
    return f'"{out}"'


def term(tokens):
    """Read one HOL4 term from tokens, last first, and write it for Shen."""
    t = tokens.pop()
    if t == "(":
        out = []
        while tokens[-1] != ")":
            out.append(term(tokens))
        tokens.pop()
        return out[0] if len(out) == 1 else "[" + " ".join(out) + "]"
    if t == "[":
        items = []
        while tokens[-1] != "]":
            if tokens[-1] == ";":
                tokens.pop()
            items.append(term(tokens))
        tokens.pop()
        out = "no-exps"
        for item in reversed(items):
            out = f"[exps-cons {item} {out}]"
        return out
    return string(t) if t[0] == '"' else NAMES[t]


def exp(x, scope=(), calls=None):
    text = hol4.exp(x, set(scope), set() if calls is None else calls)
    tokens = TOKEN.findall(text)[::-1]
    out = term(tokens)
    assert not tokens, text
    return out


def name(s):
    return string(hol4.hol(s))


def many(xs):
    return "[" + " ".join(xs) + "]"


def table(names, defs):
    return many(f"\n  [{name(f)} {many(map(name, defs[f][0]))} {exp(defs[f][1], defs[f][0])}]"
                for f in names)


def translate(label, directory, kernel):
    kept = hol4.defuns(hol4.read((directory / "kernel.kl").read_text()))
    kept.pop("shen.initialise")
    manifest = (directory / "yggdrasil.manifest.txt").read_text()
    user = re.search(r"^user=(.*)$", manifest, re.M).group(1)
    forms = hol4.read((directory / user).read_text())
    here = {**kept, **hol4.defuns(forms)}
    edges = {f: set() for f in here}
    for f, (params, body) in here.items():
        exp(body, params, edges[f])
    program, cert, seen = [], [], set()
    for form in forms:
        if isinstance(form, list) and form and form[0] == "defun":
            program.append(f"\n  [def {name(form[1])} {many(map(name, form[2]))} "
                           f"{exp(form[3], form[2])}]")
            continue
        todo, new = set(), []
        program.append(f"\n  [run {exp(form, (), todo)}]")
        todo = sorted(todo)
        while todo:
            f = todo.pop()
            if f not in seen:
                seen.add(f)
                new.append(f)
                todo += sorted(edges[f])
        cert.append(many(map(name, new)))
    writes = sorted(set().union(*[hol4.assigned([f]) for f in forms]))
    return (f"\\\\ Written by programs.py. Do not edit.\n"
            f"(closed.check {label}\n {many(map(name, writes))}\n"
            f" {table(kept, kernel)}\n {table(kept, kept)}\n {many(program)}\n"
            f" {many(cert)})\n")


def main():
    kernel_dir, out, *slices = sys.argv[1:]
    kernel = {}
    for path in sorted(pathlib.Path(kernel_dir).glob("*.kl")):
        kernel.update(hol4.defuns(hol4.read(path.read_text())))
    names = sorted({*kernel, *hol4.PRIMS, *hol4.BANNED, *hol4.FORMS})
    out = pathlib.Path(out)
    prims = many(f"[{name(k)} {v}]" for k, v in hol4.PRIMS.items())
    (out / "names.shen").write_text(
        "\\\\ Written by programs.py. Do not edit.\n"
        f"(set closed.*names* {many(map(name, names))})\n"
        f"(set closed.*prims* {prims})\n"
        f"(set closed.*constants* {many(map(name, hol4.CONSTANTS))})\n")
    for d in map(pathlib.Path, slices):
        (out / f"p-{d.name}.shen").write_text(translate(d.name, d, kernel))


if __name__ == "__main__":
    main()
