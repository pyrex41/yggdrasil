#!/usr/bin/env python3
"""Write the functions of an ANVIL bundle as terms for check.shen.

usage: bundle.py BUNDLE FUNCTION

BUNDLE is the directory that `anvil forge --buri-bundle` fills. It reads
KLambda with ../closed/programs.py. This translation is trusted.
"""
import importlib.util
import pathlib
import sys

sys.dont_write_bytecode = True
CLOSED = pathlib.Path(__file__).resolve().parent.parent / "closed"
KERNEL = CLOSED.parent.parent / "KLambda/43.9"
spec = importlib.util.spec_from_file_location("terms", CLOSED / "anvil/programs.py")
terms = importlib.util.module_from_spec(spec)
spec.loader.exec_module(terms)


def reached(names, defs):
    """names and the functions of defs that they can call."""
    seen, todo = [], list(names)
    while todo:
        f = todo.pop()
        if f in defs and f not in seen:
            seen.append(f)
            todo += called(defs[f][1], defs[f][0])
    return seen


def called(body, params):
    calls = set()
    terms.exp(body, params, calls)
    return sorted(calls)


def found(form):
    """The [sim, call, new function, its parameters] in a certificate."""
    if not isinstance(form, list):
        return []
    if form[:1] == ["sim"]:
        return [form]
    return [loop for part in form for loop in found(part)]


def written(loop):
    _, (f, *args), new, params = loop
    return terms.many([terms.name(f), terms.many(terms.exp(a, params) for a in args),
                       terms.name(new), terms.many(map(terms.name, params))])


def main():
    bundle, name = pathlib.Path(sys.argv[1]), sys.argv[2]
    before, after = (terms.hol4.defuns(terms.hol4.read((bundle / f).read_text()))
                     for f in ("spec.kl", "residual.kl"))
    # The one kernel function that these programs use.
    kernel = terms.hol4.defuns(terms.hol4.read((KERNEL / "sys.kl").read_text()))
    before.setdefault("do", kernel["do"])
    params, body = before[name]
    params2, body2 = after[name]
    if params != params2:
        sys.exit(f"the parameters of {name} changed")
    # A function that ANVIL added has the same name in every target.
    both = {**after, **before}
    used = reached([name, *called(body2, params2)], both)
    added = [f for f in used if f not in before]
    loops = {new: loop for loop in found(terms.hol4.read((bundle / "cert.kl").read_text()))
             for new in [loop[2]]}
    for f in added:
        if f not in loops:
            sys.exit(f"{name} now calls {f}, and the certificate does not say what it does")
    print("\\\\ Written by bundle.py. Do not edit.\n"
          f"(specialise.check {terms.name(name)} {terms.many(map(terms.name, params))}\n"
          f"  {terms.exp(body, params)}\n  {terms.exp(body2, params2)}\n"
          f"  {terms.table(used, both)}\n"
          f"  {terms.many(written(loops[f]) for f in added)})")


if __name__ == "__main__":
    main()
