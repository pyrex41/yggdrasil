"""Compare the stack parser with the independent Python oracle."""
import os
from pathlib import Path
import subprocess
import sys
import tempfile

HERE = Path(__file__).resolve().parent
BASE = HERE.parent / "foundations"
sys.path[:0] = [str(BASE), str(HERE.parent / "mutations")]
from decode import actions, definitions, parse, require
from actual import APPS, run


def check(work, data, mode="kernel", bad=False):
    (work / "input").write_bytes(data)
    expr = f'(do (load "decode.shen") (od.decode (read-file-as-bytelist "input") {mode}))'
    p = subprocess.run([os.environ["YGGDRASIL_HOST"], "eval", "-l", BASE / "bytes.shen",
                        "-e", expr], cwd=work, timeout=30, capture_output=True)
    if bad:
        require(p.returncode != 0 and b"outside canonical KL byte grammar" in p.stderr + p.stdout,
                (data[:50], p.stderr[-300:]))
        return
    require(p.returncode == 0 and b"COMPLETE" in p.stdout.splitlines(), p.stderr[-500:])
    forms, nodes = parse(data)
    expected = []
    defs = []
    for form in forms:
        if form.value and form.value[0].value == b"defun":
            defs.append(form)
            key, = definitions([form])
            expected.append(b"DEF %d %d %s %d" % (form.start, form.end, key, len(form.value[2].value)))
        else:
            require(mode == "app", "non-definition")
            expected.append(b"ENTRY %d %d" % (form.start, form.end))
    rows = definitions(defs)
    expected.extend(n.line() for n in nodes)
    actual = [x for x in p.stdout.splitlines() if x.startswith((b"NODE ", b"DEF ", b"ENTRY "))]
    require(expected == actual, "node, arity, entry or span drift")
    if mode == "kernel":
        print(len(rows), "definitions", len(list(actions(rows[b"shen.initialise"][1]))), "actions")


if __name__ == "__main__":
    with tempfile.TemporaryDirectory() as tmp:
        work = Path(tmp)
        run(work)
        (work / "decode.shen").write_bytes((HERE / "decode.shen").read_bytes())
        for name in APPS:
            for key in ("full", "middle", "reduced", "application"):
                check(work, (work / name / key).read_bytes(), "app" if key == "application" else "kernel")
        sample = b"(defun f (X) X)\n\n"
        for data in (b"", sample[:-1], sample + sample, sample + b"x",
                     b"(defun f (X X) X)\n\n", b"(defun  f () ())\n\n",
                     b'(defun f () "unterminated)\n\n', b"(" * 513 + b")" * 513 + b"\n\n"):
            check(work, data, bad=True)
