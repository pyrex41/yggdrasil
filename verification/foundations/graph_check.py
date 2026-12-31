"""Independent comparison of application call names and arities on the marked kernel."""
import json
import os
from pathlib import Path
import shutil
import subprocess
import tempfile

from decode import require
from dispatch import inventory

HERE = Path(__file__).resolve().parent


def native_graph(kernel, app, refusal=None):
    with tempfile.TemporaryDirectory() as directory:
        root = Path(directory)
        (root / "kernel").write_bytes(kernel)
        (root / "app").write_bytes(app)
        shutil.copyfile(HERE / "graph.shen", root / "graph.shen")
        proc = subprocess.run(
            [os.environ.get("YGGDRASIL_HOST", "shen-jit"), "eval", "-l", HERE / "bytes.shen",
             "-e", '(do (load "graph.shen") (ygc.run "kernel" "app"))'],
            cwd=root, timeout=20, capture_output=True)
    if refusal:
        require(proc.returncode and refusal in proc.stdout + proc.stderr, "wrong graph refusal")
        return
    lines = proc.stdout.splitlines()
    require(proc.returncode == 0 and lines[-1:] == [b"done"], "incomplete graph walk")
    result = {"INTERNAL": {}, "EXTERNAL": {}}
    for line in lines:
        if line.startswith((b"INTERNAL ", b"EXTERNAL ")):
            tag, f, n = line.decode("ascii").split()
            require(f not in result[tag], "ambiguous arity")
            result[tag][f] = int(n)
    return result


def static_graph(kernel, app):
    rows, graph = inventory(kernel, app, True)
    result = {"INTERNAL": {}, "EXTERNAL": {}}
    pending = [b"<top>"]
    while pending:
        for _, name, arity in graph[pending.pop()]:
            require(name is not None, "computed call")
            group = result["INTERNAL" if name in rows else "EXTERNAL"]
            key = name.decode("ascii")
            if name in rows:
                require(arity == rows[name][0], "call arity")
                if key not in group:
                    pending.append(name)
            require(group.setdefault(key, arity) == arity, "inconsistent use")
    return result


def compare(name, kernel, marked, app):
    expected = json.loads((HERE / "application-graph.json").read_bytes())[name]
    actual = native_graph(marked, app)
    require(actual == static_graph(marked, app) == expected, "application graph drift")
    native_graph(kernel, app, b"computed operator")
    prefix = app.split(b"\n\n", 1)[0] + b"\n\n"
    native_graph(marked, prefix + b"(shen.app)\n\n", b"arity mismatch")
    native_graph(marked, prefix + b"(lambda X (X 1))\n\n", b"bound operator")
    print(name, "marked application", len(actual["INTERNAL"]), "definitions",
          len(actual["EXTERNAL"]), "external obligations")
