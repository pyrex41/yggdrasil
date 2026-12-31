"""Pinned source observations for the bare-image adapter, not a runtime proof."""
from hashlib import sha256
import json
from pathlib import Path
import re

from decode import KL, require

HERE = Path(__file__).resolve().parent
SOURCES = ("src/runtime/inventory.shen", "src/runtime/primitives/primitives.shen0",
           "src/runtime/primitives/bytes.shen0", "src/runtime/primitives/io.shen0",
           "src/runtime/primitives/numbers.shen0", "src/runtime/core/objects.shen0",
           "src/runtime/program/stage.shen0", "src/port/kernel/writer.shen",
           "generated/stage0/shen-jit.forms", "generated/port/lower.kl")

STREAM = b'(pr (if (char-stream? (stoutput)) "char" "byte") (stoutput))' + KL
STREAM += b'(pr (trap-error (write-string "unexpected" (stoutput)) (lambda E " caught")) (stoutput))' + KL
STREAM += b'(pr (trap-error (write-byte 256 (stoutput)) (lambda E " invalid")) (stoutput))' + KL
STREAM += b'(do (set *hush* true) (do (pr "unexpected" (stoutput)) (set *hush* false)))' + KL
STREAM += b'(pr (if (= (intern "YggCase") (intern "yggcase")) " same" " distinct") (stoutput))' + KL


def marker(kernel):
    call = b"(write-byte V7071 V7070)"
    require(kernel.count(call) == 1, "unexpected byte writer")
    return kernel.replace(call, b"(write-byte (if (= V7072 1) 33 V7071) V7070)")


def inventory(builder):
    digests = {name: sha256((builder / name).read_bytes()).hexdigest() for name in SOURCES}
    text = (builder / SOURCES[0]).read_text().split("(define prims\n", 1)[1].split("(define members", 1)[0]
    tokens = {}
    for ident, arity, name in re.findall(r'\["([^"]+)" "([0-9])([^"]+)"\]', text):
        require(name not in tokens, "ambiguous native primitive")
        tokens[name] = [ident, int(arity)]
    graphs = json.loads((HERE / "application-graph.json").read_text())
    graphs["conditional_boot"] = {"EXTERNAL": json.loads((HERE / "boot-paths.json").read_text())["external"]}
    used = {}
    for graph in graphs.values():
        for name, arity in graph["EXTERNAL"].items():
            require(name in tokens and tokens[name][1] == arity, "missing native arity " + name)
            used[name] = tokens[name]
    return {"source_sha256": digests, "observed_primitives": used}


def check_port(builder):
    expected = json.loads((HERE / "port.json").read_text())
    require(inventory(builder) == expected, "JIT source or primitive mapping changed")
    print("JIT source mapping", len(expected["observed_primitives"]), "name/arity pairs")
