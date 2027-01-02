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
            calls = set()
            terms.exp(defs[f][1], defs[f][0], calls)
            todo += sorted(calls)
    return seen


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
    calls = set()
    terms.exp(body2, params2, calls)
    added = sorted(calls & set(after) - set(before))
    if added:
        sys.exit(f"{name} now calls {', '.join(added)}, which is new. Loops are not supported.")
    print("\\\\ Written by bundle.py. Do not edit.\n"
          f"(specialise.check {terms.name(name)} {terms.many(map(terms.name, params))}\n"
          f"  {terms.exp(body, params)}\n  {terms.exp(body2, params2)}\n"
          f"  {terms.table(reached([name, *sorted(calls)], before), before)})")


if __name__ == "__main__":
    main()
