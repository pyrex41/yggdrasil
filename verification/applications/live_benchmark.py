#!/usr/bin/env python3
"""Build and execute application image variants from the current checkout.

Each trial uses a fresh image directory, followed by two adapter launches and
a separate timed launch. Every variant uses the original application bytes.
"""
from __future__ import annotations
import argparse, platform, hashlib, json, os, random, shutil, subprocess, sys, tempfile, time
from statistics import median
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
FOUND = ROOT / "verification/foundations"
sys.path.insert(0, str(FOUND))
from candidate_audit import build
from candidate import retain_metadata, restore
from decode import require, parse
from candidate import registrations
from port import check_port
from snapshot import capture

EMPTY = b"(set *macros* ())"
MACRO = b"(set *macros* (cons (cons shen.macros (lambda X (shen.macros X))) ()))"

def run(builder: Path, repeats: int, seed: int):
    sys.path.insert(0, str(ROOT / "experiments/observers"))
    import standalone as driver
    driver.src = builder.resolve()
    check_port(driver.src)
    ledger = json.loads((ROOT / "verification/preservation/ledger.json").read_bytes())
    driver.runtime = driver.src / "build/runtime"
    driver.jit = Path(os.environ["YGGDRASIL_HOST"]).resolve()
    driver.fixtures = ROOT / "tests"
    rng = random.Random(seed)
    def reject(fn, *args):
        try:
            fn(*args)
        except ValueError:
            return
        raise AssertionError(f"negative control accepted by {fn.__name__}")
    records = []
    with tempfile.TemporaryDirectory(prefix="ygg-live-") as td:
        tmp = Path(td)
        cli = tmp / "yg"
        subprocess.run(["go", "build", "-o", cli, "."], cwd=ROOT, check=True, timeout=120)
        inputroot = tmp / "inputs"
        driver.inputs = inputroot
        driver.output = tmp / "outputs"
        for name, source in (("fib", "tests/fib.shen"), ("symbolic", "experiments/observers/symbolic.shen")):
            full_dest = tmp / ("full-" + name)
            subprocess.run([cli, "shake", source, full_dest, "--no-shake", "--host", "builtin"],
                           cwd=ROOT, check=True, timeout=90, stdout=subprocess.DEVNULL)
            pins = json.loads((ROOT / "verification/boot/controls.json").read_text())[name]["files"]
            full_files = dict(capture(full_dest, [p[0] for p in pins]))
            for key, length, digest in pins:
                require(len(full_files[key]) == length and hashlib.sha256(full_files[key]).hexdigest() == digest, key)
            app = full_files[name + ".kl"]
            ordinary_dest = tmp / ("ordinary-" + name)
            subprocess.run([cli, "shake", source, ordinary_dest, "--host", "builtin"],
                           cwd=ROOT, check=True, timeout=90, stdout=subprocess.DEVNULL)
            ordinary_files = dict(capture(ordinary_dest, full_files))
            strict_dest = tmp / ("strict-" + name)
            subprocess.run([cli, "shake", "--strict", source, strict_dest], cwd=ROOT,
                           check=True, timeout=90, stdout=subprocess.DEVNULL)
            strict_files = dict(capture(strict_dest / "reduced", full_files))
            candidate = build(name, full_files["kernel.kl"], ordinary_files["kernel.kl"], app, reject, False)
            hint = retain_metadata(full_files["kernel.kl"], ordinary_files["kernel.kl"])
            fallback = restore(full_files["kernel.kl"], hint.replace(EMPTY, MACRO), app)[0]
            kernels = {"full": full_files["kernel.kl"], "ordinary": ordinary_files["kernel.kl"],
                       "v1": strict_files["kernel.kl"], "reduced": candidate, "fallback": fallback}
            require(all(x[name + ".kl"] == app for x in (ordinary_files, strict_files)), "application drift")
            for variant, digest in (("reduced", ledger[name]["candidate"]),
                                    ("fallback", ledger[name]["macro_restored"]["sha256"])):
                require(hashlib.sha256(kernels[variant]).hexdigest() == digest, variant)
            case_root = inputroot / name / "full"
            case_root.mkdir(parents=True)
            for variant, kernel in kernels.items():
                files = dict(full_files)
                files["kernel.kl"] = kernel
                out = tmp / "variant" / name / variant
                out.mkdir(parents=True)
                for key, value in files.items():
                    (out / key).write_bytes(value)
            order = [(name, variant) for variant in kernels] * repeats
            rng.shuffle(order)
            for trial, (case, variant) in enumerate(order):
                driver.output = tmp / "outputs" / name / str(trial)
                source_dir = tmp / "variant" / case / variant
                target = inputroot / case / "full"
                if target.exists(): shutil.rmtree(target)
                shutil.copytree(source_dir, target)
                start = time.perf_counter()
                row = driver.run((case, "full", False))
                elapsed = time.perf_counter() - start
                exe = driver.output / "build" / name / "full" / "app"
                data = driver.fixtures / (name + ".stdin")
                stdin = data.read_bytes() if data.exists() else b""
                start = time.perf_counter()
                probe = subprocess.run([exe], cwd=exe.parent, input=stdin, env=driver.env,
                                       capture_output=True, timeout=30)
                launch = time.perf_counter() - start
                require((probe.returncode, probe.stdout, probe.stderr) ==
                        (row["exit"], row["stdout"].encode(), row["stderr"].encode()), "unstable launch")
                require(row["kernel_sha256"] == hashlib.sha256(kernels[variant]).hexdigest()
                        and row["user_sha256"] == {name + ".kl": ledger[name]["application"]},
                        "builder input drift")
                records.append({**row, "variant": variant, "build_plus_two_runs_seconds": elapsed,
                                "launch_seconds": launch, "image_bytes": exe.stat().st_size,
                                "definitions": len(parse(kernels[variant])[0]),
                                "registrations": len(registrations(kernels[variant])),
                                "kernel_bytes": len(kernels[variant])})
            observed = {(r["exit"], r["stdout"], r["stderr"]) for r in records if r["case"] == name}
            require(len(observed) == 1 and next(iter(observed))[0] == 0, name + " mismatch or failure")
    summary = {}
    for name in ("fib", "symbolic"):
        summary[name] = {}
        for variant in ("full", "ordinary", "v1", "reduced", "fallback"):
            vals = sorted(r["launch_seconds"] for r in records if r["case"] == name and r["variant"] == variant)
            summary[name][variant] = {"median_launch_seconds": median(vals), "mad_seconds": median(abs(x-median(vals)) for x in vals), "runs": len(vals),
                                      "kernel_bytes": next(r["kernel_bytes"] for r in records if r["case"] == name and r["variant"] == variant)}
    return {"platform": platform.platform(), "builder": hashlib.sha256(driver.jit.read_bytes()).hexdigest(), "seed": seed, "repeats": repeats, "summary": summary, "raw": records}

def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--builder", type=Path, default=Path(os.environ.get("PREPARED_JIT_024", ".")))
    ap.add_argument("--repeats", type=int, default=3)
    ap.add_argument("--seed", type=int, default=20261230)
    ap.add_argument("--output", type=Path)
    a = ap.parse_args()
    if "YGGDRASIL_HOST" not in os.environ:
        raise SystemExit("YGGDRASIL_HOST is required")
    if a.repeats < 2 or a.repeats > 20: raise SystemExit("repeats must be 2..20")
    result = run(a.builder, a.repeats, a.seed)
    data = json.dumps(result, indent=2) + "\n"
    if a.output: a.output.write_text(data)
    print(data, end="")

if __name__ == "__main__": main()
