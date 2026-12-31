"""Reconstruct the two structural judgments. Never grant semantic acceptance."""
from collections import Counter
from contextlib import redirect_stdout
import json
import os
from hashlib import sha256
from pathlib import Path
import shutil
import subprocess
import sys
import tempfile

HERE = Path(__file__).resolve().parent
BASE = HERE.parent / "foundations"
ROOT = HERE.parents[1]
sys.path.insert(0, str(BASE))
from candidate import INIT, audit_cut, intermediate, registrations, restore, retain_metadata
from decode import actions, definitions, encode, parse, require
from port import check_port

MACRO = b"(set *macros* (cons (cons shen.macros (lambda X (shen.macros X))) ()))"
EMPTY = b"(set *macros* ())"
SHARED = set("""shen.tuple shen.pvar shen.dictionary arity assoc boolean? bound?
concat do element? empty? explode fn gensym get hash hdstr integer? length map
not prolog-memory put reverse symbol? vector? @s""".split())


def digest(data):
    return sha256(data).hexdigest()


def native(work, name, full, middle, reduced, witness, reject=False):
    for path, data in dict(full=full, middle=middle, reduced=reduced, witness=witness).items():
        (work / path).write_bytes(data)
    result = subprocess.run([os.environ["YGGDRASIL_HOST"], "eval", "-l", "bytes.shen",
                             "-e", f'(do (load "ordered.shen") (load "edits.shen") (yp.files {name}))'],
                            cwd=work, capture_output=True, timeout=30)
    if reject:
        require(result.returncode and any(msg in result.stdout + result.stderr for msg in
                (b"changed bytes", b"wrong ordered witness", b"invalid boot edit")), "wrong refusal")
    else:
        require(not result.returncode and result.stdout.splitlines()[-1:] == [b"ordered-deletion"],
                result.stderr[-500:])


def ledger(kernel, expected):
    rows, nodes = parse(kernel)
    index = {n.start: n for n in nodes}
    spans = []
    for caller, offset, argc in expected:
        term = index[offset]
        head = encode(term.value[0]).decode()
        origin = ("returned procedure" if head.startswith("(") else
                  "local binding" if head.startswith("W") else "parameter")
        spans.append(dict(definition=caller, span=[offset, term.end], arity=argc,
                          context=encode(term).decode(), origin=origin, callable=head,
                          targets=None, theorem=None, status="UNKNOWN",
                          failure="unproved non-callable, arity and handler paths"))
    mentions = {}
    literals = [n for n in nodes if n.value == b"*macros*"]
    for caller, (_, body) in definitions(rows).items():
        hits = [n.start for n in literals if body.start <= n.start < body.end]
        if hits:
            mentions[caller.decode()] = hits
    return dict(dynamic=spans, macro_literals=mentions)


def bind(pins, full, app, profile):
    require(profile == pins["profile"], "unsupported port")
    for data, row in zip((full, app), pins["files"][2:], strict=True):
        require((len(data), digest(data)) == tuple(row[1:]), "unsupported source")


def refusals(pins, full, app):
    profile = pins["profile"]
    entries = list(actions(definitions(parse(full)[0])[INIT][1]))[46:229]
    duplicates = [encode(e) for e in entries if e.value[1].value[1].value == b"external"]
    a, b = duplicates
    swapped = full.replace(a, b"@SWAP@", 1).replace(b, a, 1).replace(b"@SWAP@", b, 1)
    cases = [(swapped, app, profile), (full, app, profile + "/native-table-reader")]
    # These probes must fail at the exact-input boundary, even when the
    # added dependency is not a literal registry read.
    for probe in (b"(empty? (value *macros*))", b"(length (value *macros*))",
                  b"(macroexpand x)", b"(tl (hd (value *macros*)))",
                  b"(cons (value *macros*) (value *external*))",
                  b'(value (intern (cn "*mac" "ros*")))',
                  b"(trap-error (simple-error \"x\") (lambda E (value *macros*)))",
                  b"(trap-error (simple-error \"x\") (lambda E (shen.<bterm> ())))"):
        cases.append((full, app + probe + b"\n\n", profile))
    for case in cases:
        try:
            bind(pins, *case)
        except ValueError:
            continue
        raise ValueError("unexpected admission")


def registration_goal(name, full, middle, keys):
    """Intern complete action bytes injectively across both sequences."""
    def rows(data):
        body = definitions(parse(data)[0])[INIT][1]
        return [x for x in actions(body) if x.value[0].value == b"shen.set-lambda-form-entry"]

    universe = rows(full)
    names = sorted(set(registrations(full)))
    bodies = [encode(x) for x in universe]

    def literal(xs):
        codes = [(names.index(x.value[1].value[1].value.decode()), bodies.index(encode(x)))
                 for x in xs]
        return "[" + ";".join(f"({k},{v})" for k, v in codes) + "]"

    keep = "[" + ";".join(str(i) for i, k in enumerate(names) if k in keys) + "]"
    return f"""
Theorem {name}_ordered:
  FILTER (\\row. MEM (FST row) {keep}) ({literal(universe)} : (num # num) list) =
    {literal(rows(middle))}
Proof EVAL_TAC
QED
"""


def build(work, name, source, goals):
    pins = json.loads((BASE.parent / "boot/controls.json").read_bytes())[name]
    expected = json.loads((BASE / "candidates.json").read_bytes())[name]
    directories = []
    for mode in ("full", "ordinary"):
        dest = work / (name + mode)
        subprocess.run([work / "yg", "shake", source, dest, "--host", "builtin"] +
                       (["--no-shake"] if mode == "full" else []), cwd=ROOT, check=True,
                       stdout=subprocess.DEVNULL, timeout=90)
        directories.append(dest)
    original, proposal = directories
    for path, length, pin in pins["files"]:
        data = (original / path).read_bytes()
        require(len(data) == length and digest(data) == pin, "control drift")
    app = (original / (name + ".kl")).read_bytes()
    require(app == (proposal / (name + ".kl")).read_bytes(), "application drift")
    full = (original / "kernel.kl").read_bytes()
    bind(pins, full, app, "43.9/JIT-0.24/closed-sequential-total-global-writes")
    refusals(pins, full, app)
    counts = Counter(registrations(full))
    require(sum(counts.values()) == 183 and len(counts) == 173, "registration inventory")
    ordinary = (proposal / "kernel.kl").read_bytes()
    # A syntactic policy, not evidence that direct calls read the table.
    heads = {n.value[0].value.decode() for n in parse(app)[1]
             if n.kind == b"s" and n.value and n.value[0].kind == b"a"}
    keys = SHARED | heads
    selected = [key for key in registrations(full) if key in keys]
    hint = retain_metadata(full, ordinary)
    require(registrations(hint) == selected, "application policy mismatch")
    reduced = restore(full, hint, app)[0]
    middle = intermediate(full, reduced)
    witness = (BASE / "ordered.witness").read_bytes()
    require(digest(middle) == expected["intermediate_sha256"] and
            digest(reduced) == expected["sha256"] and digest(witness) == expected["witness_sha256"],
            "wrong artifact chain")
    goals.append(registration_goal(name, full, middle, keys))
    dynamic = audit_cut(full, reduced)
    require(dynamic == expected["unresolved_dynamic"], "dispatch drift")
    native(work, name, full, middle, reduced, witness)
    seq = list(actions(definitions(parse(middle)[0])[INIT][1]))
    first = encode(seq[46])
    for changed in (middle.replace(first, b"()", 1),
                    middle.replace(first, first.replace(b"Y954", b"Y955", 1), 1),
                    middle.replace(first, first.replace(b"(shen.tuple Y954)", b"(shen.tuple)"), 1),
                    middle.replace(EMPTY, MACRO, 1), full):
        require(changed != middle, "ineffective mutation")
        native(work, name, full, changed, reduced, witness, True)
    native(work, name, full, middle, reduced, witness[:-1], True)
    native(work, "symbolic" if name == "fib" else "fib", full, middle, reduced, witness, True)
    require(hint.count(EMPTY) == 1, "ambiguous macro assignment")
    fallback, stats = restore(full, hint.replace(EMPTY, MACRO), app)
    fallback_rows = definitions(parse(fallback)[0])
    require({b"shen.<bterm>", b"shen.<bterms>"} <= fallback_rows.keys(), "cycle drift")
    return dict(application=digest(app), full=digest(full), intermediate=digest(middle),
                candidate=digest(reduced), size=len(reduced), policy_additions=sorted(set(selected)-SHARED),
                macro_restored=dict(size=len(fallback), sha256=digest(fallback),
                                    original_cycle_retained=True, deleted=stats["deleted"], within_limit=len(fallback) <= 169840),
                qualification="UNKNOWN", **ledger(reduced, dynamic))


def main():
    with redirect_stdout(sys.stderr):
        check_port(Path(os.environ["PREPARED_JIT_024"]))
    with tempfile.TemporaryDirectory() as tmp:
        work = Path(tmp)
        for path in [BASE / "bytes.shen", BASE / "ordered.shen", HERE / "edits.shen"]:
            shutil.copy(path, work)
        subprocess.run(["go", "build", "-o", work / "yg", "."], cwd=ROOT, check=True, timeout=120)
        goals = []
        report = {name: build(work, name, source, goals) for name, source in
                  [("fib", "tests/fib.shen"), ("symbolic", "experiments/observers/symbolic.shen")]}
        proof = ('open HolKernel Parse boolLib bossLib listTheory;\n'
                 'val _ = new_theory "instances";\n' + "".join(goals) + 'val _ = export_theory();\n')
        require(proof == (HERE / "instancesScript.sml").read_text(), "instance drift")
        print(json.dumps(report, indent=2, sort_keys=True))


if __name__ == "__main__":
    main()
