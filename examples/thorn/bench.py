"""Compare the same THORN searches on Shen source and Yggdrasil exports."""
import os
from pathlib import Path
import re
import shutil
from statistics import median
import subprocess
import sys
import tempfile

if len(sys.argv) not in (3, 4) or sys.argv[3:] not in ([], ["--audit"]):
    sys.exit("usage: bench.py SHEN_JIT_REPO YGGDRASIL_CLI [--audit]")
repo, cli = (Path(p).resolve() for p in sys.argv[1:3])
audit = sys.argv[3:] == ["--audit"]
sys.path.insert(0, str(repo / "tests/bench"))
from thorn_compile import AUDIT, cpu, same_proof, thorn_expected, thorn_ok

kernel = repo / ".deps/kernel/lib/thorn"
prover = repo / "build/shen-jit-thorn"
stock = [repo / "build/shen-jit-stlib", "eval", "-l", repo / "tests/thorn-setup.shen"]
cases = thorn_expected()
cases["meaning"] = [f"{n} inferences" for n in (56646, 58700, 80262400)]


def run(cmd, counters=False):
    start = cpu()
    p = subprocess.run((["/usr/bin/time", "-l"] if counters else []) + cmd,
                       cwd=d, env=dict(os.environ, YGGDRASIL_HOST=str(prover)),
                       capture_output=True, text=True, timeout=120)
    ms = (cpu() - start) * 1000
    if p.returncode:
        raise SystemExit((cmd, p.stdout[-500:], p.stderr[-500:]))
    ins = int(re.search(r"(\d+)\s+instructions retired", p.stderr)[1]) / 1e9 if counters else None
    return ms, ins, p.stdout


def problem(name):
    src = d / (name + ".shen")
    shutil.copyfile(kernel / "Problems" / src.name, src)
    out = d / name
    kl = out / (name + ".kl")
    export = run([cli, "shake", src, out])[0]
    if "user=" + kl.name not in (out / "yggdrasil.manifest.txt").read_text().splitlines():
        raise SystemExit("unexpected export")
    print(name, "export", export)
    lines = [s for s in cases[name] if s != "finished"]
    check = thorn_ok(lines)
    count = sum(s.endswith(" inferences") for s in lines)
    proofs = [d / f"proof-{i+1}" for i in range(count)] if audit else [d / "prf.txt"]
    reference = []
    jobs = {}

    def measure(cmd, counters=False):
        for path in proofs:
            path.unlink(missing_ok=True)
        ms, ins, text = run(cmd, counters)
        data = [path.read_bytes() for path in proofs]
        if not check(text) or (reference and not all(map(same_proof, reference, data))):
            raise SystemExit(("changed result", cmd, text[-300:]))
        if not reference:
            reference.extend(data)
        return ms, ins

    for label, path in (("source", src), ("KL", kl)):
        exe = d / (name + "-" + label)
        for proof in proofs:
            proof.unlink(missing_ok=True)
        build = run([host, "script", repo / "tools/thorn-compile.shen", "--closed", path, exe])[0]
        if any(p.exists() for p in proofs):
            raise SystemExit("proof during build")
        if not reference:
            measure(stock + ["-l", src])
        print(name, label, "build/first", build, measure([exe])[0])
        jobs[label, "stock"] = stock + ["-l", path]
        jobs[label, "closed"] = [exe]

    keys = [("source", "stock"), ("KL", "stock"), ("source", "closed"), ("KL", "closed")]
    if audit:
        for key in keys:
            measure(jobs[key])
        print(name, count, "queries verified")
        return
    for counters in (False, True) if sys.platform == "darwin" else (False,):
        samples = {k: [] for k in keys}
        for i in range(len(keys)):
            for k in keys[i:] + keys[:i]:
                samples[k].append(measure(jobs[k], counters)[int(counters)])
        for k, values in samples.items():
            print(name, *k, "G" if counters else "ms", median(values), values)


with tempfile.TemporaryDirectory() as tmp:
    d = Path(tmp)
    for filename in ("datatypes.shen", "THORN20.shen"):
        shutil.copyfile(kernel / filename, d / filename)
    host = prover
    if audit:
        stock.extend(AUDIT)
        run([prover, "eval", *AUDIT, "-e", '(shen-jit.save-executable "audit" [])'])
        host = d / "audit"
    for case in ("schubert", "meaning", "set", "groups"):
        problem(case)
