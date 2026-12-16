"""Compare THORN images with live source inspection and/or idle pool removal."""
import argparse
import json
import os
from pathlib import Path
import re
import shutil
import subprocess
import sys
import tempfile
import time
from statistics import median

from fixtures import check_revision

HERE = Path(__file__).resolve().parent
YGG = HERE.parents[1]
parser = argparse.ArgumentParser(description=__doc__)
parser.add_argument("repo", type=Path)
parser.add_argument("--rounds", type=int, default=3)
parser.add_argument("--output", type=Path, required=True, help="new results directory")
parser.add_argument("--startup", action="store_true", help="time launch and exit before search separately")
args = parser.parse_args()
if not 1 <= args.rounds <= 30:
    parser.error("--rounds must be 1 to 30")
repo = args.repo.resolve()
check_revision(repo)
sys.path.insert(0, str(repo / "tests/bench"))
from thorn_compile import AUDIT, problem_cases, same_proof, thorn_ok

prover = repo / "build/shen-jit-thorn"
kernel = repo / ".deps/kernel/lib/thorn"
compose = os.environ.get("COMPOSE", "shen-compose")
results = args.output.resolve()
results.mkdir()
layers = {"base": [], "inspect": ["inspect"], "trim": ["trim"],
          "rebuild": ["rebuild"], "guarded": ["inspect", "rebuild", "guard"]}


if args.startup:
    layers = {k: layers[k] + ["startup"] for k in ("base", "guarded")}


def run(cmd, report=False, measure=False):
    env = os.environ.copy()
    env.pop("SHEN_JIT_CLOSED_REPORT", None)
    if report:
        env["SHEN_JIT_CLOSED_REPORT"] = "all"
    if measure:
        cmd = ["/usr/bin/time", "-l" if sys.platform == "darwin" else "-v", *cmd]
        env["LC_ALL"] = "C"
    started = time.monotonic()
    p = subprocess.run(cmd, cwd=work, text=True, capture_output=True, timeout=120, env=env)
    ms = 1000 * (time.monotonic() - started)
    if p.returncode:
        raise RuntimeError((cmd, p.stdout[-400:], p.stderr[-800:]))
    return p.stdout, p.stderr, ms


def prepare():
    if run([compose, "--version"])[0].strip() != "shen-compose 0.4.0":
        raise RuntimeError("expected shen-compose 0.4.0")
    shutil.copytree(YGG / "KLambda/43.9", work / "KLambda/43.9")
    for f in ("datatypes.shen", "THORN20.shen"):
        shutil.copy(kernel / f, work)
    for mode, names in layers.items():
        if names:
            dest = work / mode
            dest.mkdir()
            cmd = [compose, "--source", repo / "tools", "--file", "thorn-program.shen"]
            for name in names:
                cmd.extend(["--layer", HERE / "post" / name])
            run([*cmd, "--output", dest])
            run([*cmd, "--output", dest, "--check"])
    if not args.startup:
        run([prover, "eval", *AUDIT, "-e", '(shen-jit.save-executable "audit" [])'])


def build(mode, cache, source, exe, audit):
    cmd = [work / "audit" if audit else prover, "eval"]
    if "inspect" in layers[mode]:
        cmd.extend(["-l", YGG / "yggdrasil.shen"])
    if layers[mode]:
        cmd.extend(["-l", work / mode / "thorn-program.shen"])
    if cache:
        cmd.extend(["-e", "(thorn.memo.configure auto auto auto)"])
    expr = f'(thorn.compile-closed "{source.name}" "{exe.name}")'
    for file in ("basic.txt", "extra.txt"):
        (work / file).unlink(missing_ok=True)
    for f in work.glob("proof-*"):
        f.unlink()
    (work / "prf.txt").unlink(missing_ok=True)
    _, report, ms = run([*cmd, "-e", expr], report=not audit)
    if not exe.is_file() or list(work.glob("proof-*")) or (work / "prf.txt").exists():
        raise RuntimeError("missing executable or search during build")
    if audit:
        return
    (results / (exe.name + ".report")).write_text(report)
    functions = set(re.findall(r"^\s*\d+\s+function\s+(\S+)", report, re.M))
    row = dict(bytes=exe.stat().st_size, build_ms=ms, functions=len(functions),
               image=int(re.search(r"closed image: (\d+) bytes", report)[1]))
    if not functions:
        raise RuntimeError("empty closed report")
    if "inspect" in layers[mode]:
        for kind in ("basic", "extra"):
            seen = set((work / (kind + ".txt")).read_text().splitlines())
            row[kind] = dict(missing=sorted(functions - seen), extra=sorted(seen - functions))
    pool = re.search(r"(?m)^ *([0-9]+) +global +shen-jit\.\*free-prolog-vectors", report)
    row["pool_bytes"] = int(pool[1]) if pool else None
    return row


def observers():
    # Negative controls. Two tempting shortcuts must demonstrably fail.
    for case, broken in (("observer", {"trim"}), ("alias", {"trim", "rebuild"})):
        src = work / (case + ".shen")
        shutil.copy(HERE / "post" / src.name, src)
        for mode in layers:
            exe = work / (case + "-" + mode)
            build(mode, False, src, exe, False)
            out = run([exe])[0]
            want = "false" if mode in broken else "true"
            if out.strip().splitlines()[-1] != want or ("is unproved" in out) != (want == "false"):
                raise RuntimeError((case, mode, out))
            print(case, mode, want)


def problem(name, expected):
    source = work / (name + ".shen")
    shutil.copy(kernel / "Problems" / source.name, source)
    data = source.read_bytes()
    check = thorn_ok([line for line in expected if line != "finished"])
    files = [work / f"proof-{i+1}" for i in range(sum(line.endswith(" inferences") for line in expected))]
    stock = [repo / "build/shen-jit-stlib", "eval", "-l", repo / "tools/thorn-setup.shen"]
    for f in files:
        f.unlink(missing_ok=True)
    if not files or not check(run([*stock, *AUDIT, "-l", source])[0]):
        raise RuntimeError(("stock", name))
    reference = [f.read_bytes() for f in files]
    jobs = {}
    for cache in (False, True):
        for mode in layers:
            key = name + ("-cache-" if cache else "-plain-") + mode
            audit = work / (key + "-audit")
            build(mode, cache, source, audit, True)
            if not check(run([audit])[0]) or not all(
                    same_proof(a, f.read_bytes(), data) for a, f in zip(reference, files)):
                raise RuntimeError(("query proof mismatch", key))
            exe = work / key
            jobs[exe] = build(mode, cache, source, exe, False)
            jobs[exe]["samples"] = []
    order = list(jobs)
    for i in range(args.rounds):
        for exe in order:
            proof = work / "prf.txt"
            proof.unlink(missing_ok=True)
            output, stats, ms = run([exe], measure=True)
            if not check(output) or not same_proof(reference[-1], proof.read_bytes(), data):
                raise RuntimeError(("result mismatch", exe))
            if sys.platform == "darwin":
                rss = int(re.search(r"(\d+)\s+maximum resident set size", stats)[1]) / 1024
            else:
                rss = int(re.search(r"Maximum resident set size \(kbytes\):\s+(\d+)", stats)[1])
            jobs[exe]["samples"].append([ms, rss])
        order = order[3:] + order[:3]
    for exe, row in jobs.items():
        wall, rss = map(median, zip(*row["samples"]))
        print(exe.name, row["bytes"], row["image"], round(row["build_ms"], 1),
              round(wall, 1), int(rss), flush=True)
    (results / (name + ".json")).write_text(json.dumps({k.name: v for k, v in jobs.items()}, indent=2))


def startup(name, expected):
    source = work / (name + ".shen")
    shutil.copy(kernel / "Problems" / source.name, source)
    check = thorn_ok([s for s in expected if s != "finished"])
    samples = {}
    for mode in layers:
        exe = work / (name + "-cache-" + mode)
        build(mode, True, source, exe, False)
        if not check(run([exe])[0]):
            raise RuntimeError(("control did not run queries", exe))
        samples[exe] = []
    for i in range(args.rounds):
        for exe in list(samples)[::1 if i % 2 else -1]:
            out, _, ms = run([exe, "--startup"])
            if out.strip() != "READY":
                raise RuntimeError((exe, out))
            samples[exe].append(ms)
    for exe, values in samples.items():
        print(exe.name, round(median(values), 3), flush=True)
    (results / (name + ".json")).write_text(json.dumps({k.name: v for k, v in samples.items()}))


with tempfile.TemporaryDirectory() as tmp:
    work = Path(tmp)
    prepare()
    if not args.startup:
        observers()
    cases = problem_cases()
    print("variant startup_ms" if args.startup else "variant executable_B image_B build_ms run_ms peak_KiB")
    for case in ("schubert", "meaning", "set", "groups"):
        (startup if args.startup else problem)(case, cases[case])
