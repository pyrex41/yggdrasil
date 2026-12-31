"""Compare independent parsers on private snapshots. Never load artifact text."""
import argparse
import hashlib
import sys
import json
import os
from pathlib import Path
import subprocess
import tempfile

from candidate_audit import build
from dispatch import reports
from graph_check import compare
from port import STREAM, check_port, marker
from signature import PROBE, RETURN_PROBE, intervention
from snapshot import capture, stage
from decode import KL, actions, definitions, encode, manifest, operation, parse, require

HERE = Path(__file__).resolve().parent
ROOT = HERE.parents[1]
BOOT = HERE.parent / "boot"


def native(data, sep):
    require(len(data) <= 400000, "input budget")
    with tempfile.TemporaryDirectory() as directory:
        (Path(directory) / "input").write_bytes(data)
        delimiter = "[10 10]" if sep == KL else "[10]"
        proc = subprocess.run([os.environ.get("YGGDRASIL_HOST", "shen-jit"), "eval",
                               "-l", HERE / "bytes.shen", "-e", f'(yb2.decode "input" {delimiter})'],
                              cwd=directory, timeout=20, capture_output=True)
    if proc.returncode:
        if b"outside canonical KL byte grammar" in proc.stderr + proc.stdout:
            raise ValueError("native refusal")
        raise RuntimeError(proc.stderr[:512])
    lines = proc.stdout.splitlines()
    require(b"COMPLETE" in lines, "missing completion")
    return [line for line in lines if line.startswith(b"NODE ")]


def agree(data, sep=KL):
    roots, nodes = parse(data, sep)
    require(b"".join(encode(r) + sep for r in roots) == data, "round trip")
    require(native(data, sep) == [n.line() for n in nodes], "parse disagreement")
    return roots


def bundle(files, users):
    require(users and len(set(users)) == len(users), "user inventory")
    require(list(files) == ["yggdrasil.manifest", "yggdrasil.manifest.txt", "kernel.kl", *users],
            "inventory order")
    rows = definitions(agree(files["kernel.kl"]))
    require(rows.get(b"shen.initialise", (-1,))[0] == 0, "missing nullary boot")
    functions, app = {}, []
    for name in users:
        require(name.endswith(".kl") and "/" not in name and "\\" not in name, "filename")
        for form in agree(files[name]):
            if form.value and form.value[0].value == b"defun":
                for key, (arity, _) in definitions([form]).items():
                    require(key not in functions and key not in rows, "shadowed definition")
                    functions[key] = arity
            else:
                app.append(form)
    require(app, "missing application")
    manifest(agree(files["yggdrasil.manifest"], b"\n"), files["yggdrasil.manifest.txt"],
             [x.encode() for x in users], functions)
    return rows, app


def reject(fn, *args):
    try:
        fn(*args)
    except ValueError:
        return
    raise AssertionError(f"accepted negative control for {fn.__name__}")


def controls():
    for raw in (b"", b"(ok)\n\njunk", b"((x)\n\n", b'(x "\\q")\n\n',
                b"(x  y)\n\n", b"(x )\n\n", b"(x\x00)\n\n", b"(" * 513 + b")" * 513 + KL,
                b"(" + b"x" * 257 + b")" + KL, b"(x)\n"):
        reject(parse, raw)
        reject(native, raw, KL)
    agree(b'(simple-error "inert ) (\n")\n\n')
    agree(b"(" * 512 + b")" * 512 + KL)
    agree(b"(" + b"x" * 256 + b")" + KL)
    reject(parse, b"x" * 400001)
    reject(native, b"x" * 400001, KL)
    reject(definitions, agree(b"(defun f () x)\n\n" * 2))
    reject(definitions, agree(b"(defun f (X X) x)\n\n"))
    try:
        reject(parse, b"(x)\n\n")
    except AssertionError:
        return
    raise AssertionError("negative harness")


def images(builder, private, files, name, variant="full", suffix=""):
    # Fixtures and fixed interventions derive from pinned sources only.
    sys.path.insert(0, str(ROOT / "experiments/observers"))
    import standalone as driver
    driver.src = builder.resolve()
    driver.runtime = driver.src / "build/runtime"
    driver.jit = Path(os.environ["YGGDRASIL_HOST"]).resolve()
    driver.fixtures = ROOT / "tests"
    driver.inputs = private.parent.parent
    expected = {"fib": "fib 20 = 6765\n", "symbolic": "[blue green blue]\n"}
    if variant == "write-marker":
        expected[name] = "!" + expected[name][1:]
    with tempfile.TemporaryDirectory() as output:
        driver.output = Path(output)
        for fixed in (False, True):
            row = driver.run((name, "full", fixed))
            require((row["exit"], row["stdout"], row["stderr"]) == (0, expected[name] + suffix, ""),
                    (variant, row["exit"], row["stdout"][:100], row["stderr"][:100]))
            require(row["kernel_sha256"] == hashlib.sha256(files["kernel.kl"]).hexdigest(), "kernel")
            user = name + ".kl"
            require(row["user_sha256"] == {user: hashlib.sha256(files[user]).hexdigest()}, "user")
            require(tuple(capture(private, files).items()) == tuple(files.items()), "stage changed")
            print(name, variant, "fixed" if fixed else "ordinary", "two identical launches", row["stdout"].strip())


def fixture_bytes(name, raw, theory="applicationScript.sml"):
    # The theory uses the common ASCII string escapes for LF and quote.
    prefix = "  " + name + "_file = ascii "
    lines = (HERE / theory).read_text().splitlines()
    literal, = [line.removeprefix(prefix) for line in lines if line.startswith(prefix)]
    require(json.loads(literal).encode("ascii") == raw, "different HOL application bytes")


VECTOR_PROBE = b'(pr (shen.app (cons (value shen.*empty-absvector*) ()) "" shen.a) (stoutput))' + KL


METADATA = PROBE + b'(pr (if (cons? (value *macros*)) " macros" " none") (stoutput))' + KL
for key in (b"+", b"cons"):
    METADATA += (b'(pr (trap-error (do (get ' + key + b' shen.lambda-form (value *property-vector*)) '
                 b'" yes") (lambda E " no")) (stoutput))' + KL)


def instrument(kernel):
    forms = parse(kernel)[0]
    target, = [x for x in forms if len(x.value) == 4 and x.value[1].value == b"shen.arg->str"]
    start, end = target.start, target.end + len(KL)
    original = kernel[start:end]
    fixture_bytes("original", original, "routeScript.sml")
    marker = original.replace(b"(shen.vector->str V7118 V7119)", b'"VECTOR-HIT"')
    fixture_bytes("marked", marker, "routeScript.sml")
    require(original != marker, "missing marker")
    reject(fixture_bytes, "original", marker, "routeScript.sml")
    reject(fixture_bytes, "marked", original, "routeScript.sml")
    print("printer span", start, end)
    return kernel[:start] + marker + kernel[end:]


def run(builder=None, experiment=False, audit_deletion=False):
    controls()
    if builder:
        check_port(builder)
    baseline = json.loads((BOOT / "controls.json").read_bytes())
    evidence = [json.loads(line) for line in (BOOT / "evidence/actions.jsonl").read_bytes().splitlines()]
    with tempfile.TemporaryDirectory() as directory:
        cli = Path(directory) / "yg"
        subprocess.run(["go", "build", "-o", cli, "."], cwd=ROOT, check=True, timeout=120)
        for name, src in [("fib", "tests/fib.shen"), ("symbolic", "experiments/observers/symbolic.shen")]:
            dest = cli.parent / name
            subprocess.run([cli, "shake", src, dest, "--no-shake", "--host", "builtin"],
                           cwd=ROOT, check=True, timeout=90, stdout=subprocess.DEVNULL)
            pins = baseline[name]["files"]
            files = capture(dest, [pin[0] for pin in pins])
            for path, length, digest in pins:
                raw = files[path]
                require(len(raw) == length and hashlib.sha256(raw).hexdigest() == digest, "snapshot")
            application = files[name + ".kl"]
            fixture_bytes(name, application)
            altered = application.replace(b"fib 20)", b"fib 21)") if name == "fib" else application.replace(b"blue", b"brown")
            reject(fixture_bytes, name, altered)
            rows, app = bundle(files, [name + ".kl"])
            actual = [dict(index=i, start=x.start, end=x.end, operation=operation(x).decode(),
                           form=files["kernel.kl"][x.start:x.end].decode())
                      for i, x in enumerate(actions(rows[b"shen.initialise"][1]))]
            require(actual == evidence, "boot action mismatch")
            print(name, len(rows), "definitions", len(app), "application forms", len(actual), "actions")
            with stage(files, name) as private:
                if builder:
                    images(builder, private, files, name)
                require(tuple(capture(private, files).items()) == tuple(files.items()), "staging")
            marked = instrument(files["kernel.kl"])
            compare(name, files["kernel.kl"], marked, application)
            ordinary = cli.parent / ("ordinary-" + name)
            subprocess.run([cli, "shake", src, ordinary, "--host", "builtin"],
                           cwd=ROOT, check=True, timeout=90, stdout=subprocess.DEVNULL)
            proposed = capture(ordinary, files)
            require(proposed[name + ".kl"] == application, "ordinary application drift")
            candidate = build(name, files["kernel.kl"], proposed["kernel.kl"],
                              application, reject, audit_deletion)
            changed = intervention(files["kernel.kl"], rows)
            diagnostic = reports(files["kernel.kl"], files[name + ".kl"])
            pinned = json.loads((HERE / "dispatch.json").read_text())
            require(json.loads(json.dumps(diagnostic)) == pinned, "dispatch drift")
            if experiment:
                require(builder, "experiment requires prepared builder")
                for variant, kernel, probe, suffix in [
                        ("candidate", candidate, b"", ""),
                        ("metadata", files["kernel.kl"], METADATA, "present macros yes yes"),
                        ("candidate-probe", candidate, METADATA,
                         "present none yes no" if name == "fib" else "present none no yes"),
                        ("write-marker", marker(files["kernel.kl"]), b"", ""),
                        ("stream", files["kernel.kl"], STREAM, "byte caught invalid distinct"),
                        ("marked", marked, b"", ""),
                        ("vector", files["kernel.kl"], VECTOR_PROBE, "[<<>>]"),
                        ("marked-vector", marked, VECTOR_PROBE, "[VECTOR-HIT]"),
                        ("cut", changed, b"", ""),
                        ("original-probe", files["kernel.kl"], PROBE, "present"),
                        ("cut-probe", changed, PROBE, "empty"),
                        ("original-return", files["kernel.kl"], RETURN_PROBE, "present"),
                        ("cut-return", changed, RETURN_PROBE, "empty")]:
                    if probe and name != "fib" and variant not in ("metadata", "candidate-probe"):
                        continue
                    altered = {**files, "kernel.kl": kernel, name + ".kl": files[name + ".kl"] + probe}
                    bundle(altered, [name + ".kl"])
                    with stage(altered, name) as private:
                        images(builder, private, altered, name, variant, suffix)
            if name == "fib":
                multi(files)


def multi(files):
    # A second application file with one inert top-level call.
    users = ["fib.kl", "second.kl"]
    pair = {**files, "second.kl": b"(fib 1)\n\n"}
    for suffix, line in [("", b'("user" "second.kl")'), (".txt", b"user=second.kl")]:
        key = "yggdrasil.manifest" + suffix
        lines = pair[key].splitlines(keepends=True)
        lines.insert(5, line + b"\n")
        pair[key] = b"".join(lines)
    require(len(bundle(pair, users)[1]) == 2, "multi-file")
    reject(bundle, {**pair, "yggdrasil.manifest.txt": files["yggdrasil.manifest.txt"]}, users)
    swapped = dict(pair)
    swapped["fib.kl"] = swapped.pop("fib.kl")
    reject(bundle, swapped, users[::-1])
    reject(bundle, {**pair, "second.kl": files["fib.kl"]}, users)
    print("multi-file and mutation checks passed")


if __name__ == "__main__":
    parser = argparse.ArgumentParser()
    parser.add_argument("--images", type=Path)
    parser.add_argument("--experiment", action="store_true")
    parser.add_argument("--audit-deletion", action="store_true")
    args = parser.parse_args()
    run(args.images, args.experiment, args.audit_deletion)
