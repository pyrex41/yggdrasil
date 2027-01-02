#!/usr/bin/env python3
"""Translate closed-profile slices into HOL4 and have it check each one.

usage: programs.py KERNEL_DIR OUT_DIR GROUPS SLICE_DIR...

KERNEL_DIR holds the unmodified kernel's .kl files. Each SLICE_DIR is the
output of `yggdrasil shake --closed`. Writes GROUPS theory scripts to OUT_DIR.
HOL4 runs the rules on each program and derives the theorem for it. This
translation is trusted, as is HOL4's reading of the files it writes.
"""
import pathlib
import re
import sys

PRIMS = {"+": 2, "-": 2, "*": 2, "/": 2, "<": 2, ">": 2, "<=": 2, ">=": 2,
         "=": 2, "cons": 2, "hd": 1, "tl": 1, "cons?": 1, "number?": 1,
         "string?": 1, "cn": 2, "pos": 2, "tlstr": 1, "str": 1,
         "string->n": 1, "n->string": 1, "simple-error": 1,
         "error-to-string": 1, "read-byte": 1, "write-byte": 2,
         "char-stream?": 1, "write-string": 2}
BANNED = {"eval-kl": 1, "intern": 1, "type": 2, "absvector": 1,
          "absvector?": 1, "address->": 3, "<-address": 2, "open": 2,
          "close": 1, "get-time": 1, "read-unit-string": 1}
FORMS = ["set", "value", "defun", "lambda", "let", "if", "cond", "and", "or",
         "freeze", "trap-error"]
CONSTANTS = ["*stinput*", "*stoutput*", "*hush*",
             "*maximum-print-sequence-size*"]
NUMBER = re.compile(r"[+-]*(\d+(\.\d+)?|\.\d+)(e[+-]?\d+)?\Z")


class Text(str):
    """A KLambda string, as opposed to a symbol or number."""


def read(source):
    stack = [[]]
    for token in re.findall(r'"[^"]*"|[()]|[^\s()"]+', source):
        if token == "(":
            stack.append([])
        elif token == ")":
            done = stack.pop()
            stack[-1].append(done)
        else:
            stack[-1].append(Text(token[1:-1]) if token[0] == '"' else token)
    if len(stack) != 1:
        raise ValueError("unbalanced KLambda")
    return stack[0]


def hol(s):
    plain = re.compile(r"[A-Za-z0-9 .,:;=<>/?!_-]")
    return '"' + "".join(chr(b) if plain.match(chr(b)) else "\\%03d" % b
                         for b in s.encode()) + '"'


def many(xs):
    return "[" + ";".join(xs) + "]"


TRUE, FALSE = "(Lit (LBool T))", "(Lit (LBool F))"


def exp(x, scope, calls):
    """The HOL term for x. Names of functions called are added to calls."""
    def sub(y, more=()):
        return exp(y, scope | set(more), calls)
    if isinstance(x, Text):
        return f"(Lit (LStr {hol(x)}))"
    if isinstance(x, str):
        if x in scope:
            return f"(Var {hol(x)})"
        if x in ("true", "false"):
            return TRUE if x == "true" else FALSE
        kind = "LNum" if NUMBER.match(x) else "LSym"
        return f"(Lit ({kind} {hol(x)}))"
    if not x:
        return "(Lit LNil)"
    f, args = x[0], x[1:]
    if isinstance(f, list) or f in scope:
        if not args:
            return f"(Thaw {sub(f)})"
        out = sub(f)
        for a in args:
            out = f"(App {out} {sub(a)})"
        return out
    if isinstance(f, Text) or NUMBER.match(f):
        raise ValueError(f"cannot apply {f!r}")
    if f == "lambda":
        return f"(Lam {hol(args[0])} {sub(args[1], [args[0]])})"
    if f == "let":
        return f"(Let {hol(args[0])} {sub(args[1])} {sub(args[2], [args[0]])})"
    if f == "if":
        return "(If %s %s %s)" % tuple(map(sub, args))
    if f == "and":
        return f"(If {sub(args[0])} (If {sub(args[1])} {TRUE} {FALSE}) {FALSE})"
    if f == "or":
        return f"(If {sub(args[0])} {TRUE} (If {sub(args[1])} {TRUE} {FALSE}))"
    if f == "cond":
        # With no case left, KLambda raises an error. So does this.
        out = '(Prim "simple-error" [Lit (LStr "cond")])'
        for test, result in reversed(args):
            if test == "true":
                out = sub(result)
            else:
                out = f"(If {sub(test)} {sub(result)} {out})"
        return out
    if f == "freeze":
        return f"(Freeze {sub(args[0])})"
    if f == "trap-error":
        return f"(Trap {sub(args[0])} {sub(args[1])})"
    if f == "set" and args[0] not in scope and isinstance(args[0], str):
        return f"(Set {hol(args[0])} {sub(args[1])})"
    if f == "value" and args[0] not in scope and isinstance(args[0], str):
        return f"(Value {hol(args[0])})"
    if f == "shen.f-error" and isinstance(args[0], str):
        return f"(MatchFail {hol(args[0])})"
    row = many([sub(a) for a in args])
    if f in PRIMS or f in BANNED:
        return f"(Prim {hol(f)} {row})"
    calls.add(f)
    return f"(Call {hol(f)} {row})"


def assigned(x):
    if not isinstance(x, list):
        return set()
    out = set().union(*map(assigned, x)) if x else set()
    if len(x) == 3 and x[0] == "set" and isinstance(x[1], str):
        out.add(x[1])
    return out


def defuns(forms):
    return {f[1]: (f[2], f[3]) for f in forms
            if isinstance(f, list) and f and f[0] == "defun"}


def rows(names, defs):
    out = []
    for name in names:
        params, body = defs[name]
        out.append(f"({hol(name)},({many(map(hol, params))},"
                   f"{exp(body, set(params), set())}))")
    return "[" + ";\n ".join(out) + "]"


def translate(label, directory, kernel):
    kept = defuns(read((directory / "kernel.kl").read_text()))
    kept.pop("shen.initialise")
    manifest = (directory / "yggdrasil.manifest.txt").read_text()
    user = re.search(r"^user=(.*)$", manifest, re.M).group(1)
    forms = read((directory / user).read_text())
    own = defuns(forms)
    here = {**kept, **own}
    edges = {}
    for name, (params, body) in here.items():
        edges[name] = set()
        exp(body, set(params), edges[name])
    program, cert, seen = [], [], set()
    for form in forms:
        if isinstance(form, list) and form and form[0] == "defun":
            program.append(f"Def {hol(form[1])} {many(map(hol, form[2]))} "
                           f"{exp(form[3], set(form[2]), set())}")
            continue
        todo, new = set(), []
        program.append("Expr " + exp(form, set(), todo))
        todo = sorted(todo)
        while todo:
            name = todo.pop()
            if name not in seen:
                seen.add(name)
                new.append(name)
                todo += sorted(edges[name])
        cert.append(many([f"({hol(f)},{len(here[f][0])})" for f in new]))
    writes = sorted(set().union(*[assigned([f]) for f in forms]))
    names = "++".join([many(map(hol, own)), "kernel_names"])
    return f"""
Definition {label}_kernel_def:
  {label}_kernel = {rows(kept, kernel)}
End
Definition {label}_kept_def:
  {label}_kept = {rows(kept, kept)}
End
Definition {label}_program_def:
  {label}_program = {"[" + ";{0} ".format(chr(10)).join(program) + "]"}
End
Definition {label}_cert_def:
  {label}_cert = {many(cert)}:(string # num) list list
End
val {label}_checked = save_thm("{label}_checked", run_rules
  ``{names}`` ``{many(map(hol, writes)) if writes else "[]:string list"}``
  ``{label}_kernel`` ``{label}_kept`` ``{label}_program``
  ``{label}_cert``);
"""


HEAD = r"""(* Written by programs.py. Do not edit. *)
open HolKernel Parse boolLib bossLib closedModelTheory closedCheckTheory
     closedNamesTheory;
val _ = new_theory "%s";

(* Run the proved checker by inference, then apply the theorem. *)
fun run_rules names writes kernel kept program cert =
  let
    val th = SPEC_ALL checked |> Q.INST [`sh` |-> `w ++ consts`]
      |> INST [``n:string list`` |-> names, ``w:string list`` |-> writes,
               ``p:(string # num) list`` |-> ``prims``,
               ``consts:string list`` |-> ``constants``,
               ``kernel:(string # string list # exp) list`` |-> kernel,
               ``kept:(string # string list # exp) list`` |-> kept,
               ``program:form list`` |-> program,
               ``cert:(string # num) list list`` |-> cert]
    val side = EQT_ELIM (EVAL (fst (dest_imp (concl th))))
      handle HOL_ERR _ =>
        raise mk_HOL_ERR "programs" "run_rules"
          ("refused: " ^ term_to_string program)
  in GEN_ALL (MP th side) end
"""


def main():
    kernel_dir, out, groups, *slices = sys.argv[1:]
    kernel = {}
    for path in sorted(pathlib.Path(kernel_dir).glob("*.kl")):
        kernel.update(defuns(read(path.read_text())))
    names = sorted({*kernel, *PRIMS, *BANNED, *FORMS})
    out, groups = pathlib.Path(out), int(groups)
    prims = many([f"({hol(k)},{v})" for k, v in PRIMS.items()])
    (out / "closedNamesScript.sml").write_text(
        "(* Written by programs.py. Do not edit. *)\n"
        "open HolKernel Parse boolLib bossLib stringTheory;\n"
        'val _ = new_theory "closedNames";\n'
        f"Definition kernel_names_def:\n  kernel_names = {many(map(hol, names))}\nEnd\n"
        f"Definition prims_def:\n  prims = {prims}:(string # num) list\nEnd\n"
        f"Definition constants_def:\n  constants = {many(map(hol, CONSTANTS))}\nEnd\n"
        "val _ = export_theory();\n")
    parts = [[] for _ in range(groups)]
    for i, d in enumerate(map(pathlib.Path, slices)):
        label = "p_" + re.sub(r"\W", "_", d.name)
        parts[i % groups].append(translate(label, d, kernel))
    for i, part in enumerate(parts):
        theory = f"closedPrograms{i}"
        (out / f"{theory}Script.sml").write_text(
            HEAD % theory + "".join(part) + "val _ = export_theory();\n")


if __name__ == "__main__":
    main()
