#!/usr/bin/env python3
"""Reconstruct the frozen cohort classifications without paper prose."""
from pathlib import Path
import json
import csv
from statistics import median
from zipfile import ZipFile

ROOT = Path(__file__).resolve().parents[2] / "research" / "mac"


def pairs(path):
    rows = json.loads(path.read_text())
    assert len(rows) % 2 == 0
    out = []
    for full, reduced in zip(rows[::2], rows[1::2]):
        assert (full["side"], reduced["side"]) == ("full", "slice")
        for key in ("case", "user_sha256", "stdin_sha256"):
            assert full[key] == reduced[key], (path, key)
        equal = all(full[k] == reduced[k] for k in ("exit", "stdout", "stderr"))
        failed = full["exit"] != 0 or reduced["exit"] != 0
        out.append((full["case"], equal, failed))
    return out


def classify(path):
    rows = pairs(path)
    return {
        "cases": len(rows),
        "matching_successes": sum(equal and not failed for _, equal, failed in rows),
        "matching_failures": sum(equal and failed for _, equal, failed in rows),
        "differences": sum(not equal for _, equal, _ in rows),
        "difference_cases": [name for name, equal, _ in rows if not equal],
    }


def main():
    if not __debug__:
        raise RuntimeError("Run with assertions enabled")
    review = Path(__file__).resolve().parent
    with (review / "samples.csv").open(newline="") as stream:
        samples = list(csv.DictReader(stream))
    for fixture in sorted({r["fixture"] for r in samples}):
        runs = [r for r in samples if r["fixture"] == fixture]
        assert len(runs) == 12
        print(fixture, "work, Warshall, rules (ms)",
              [median(float(r[k]) for r in runs) for k in ("work_ms", "warshall_ms", "rules_ms")])
    interventions = json.loads((review / "ablation.json").read_text())
    for r in interventions:
        assert r["user_sha256"] == interventions[0]["user_sha256"] and r["eval_support"]
        print("registration", r["case"], r["stdout"].strip())
    project = ROOT.parents[1]
    for suffix in ("results.json", "fixed-results.json"):
        print("early", suffix, classify(project / "evidence/jit024" / suffix))
    for phase in ("before", "after"):
        root = ROOT / phase
        print(phase)
        for filename in ("ordinary-results.json", "ordinary-fixed-results.json",
                         "paired.json", "fixed.json", "strict-results.json",
                         "strict-fixed-results.json"):
            result = classify(root / filename)
            failed = [name for name, same, error in pairs(root / filename) if same and error]
            print(filename, result, "matched failures", failed)
        scope = dict(line.split()[:2] for line in (root / "scope.txt").read_text().splitlines())
        originals = {name for name, _, _ in pairs(root / "ordinary-results.json")}
        print("original refusals", sorted(n for n in originals if scope[n] == "refused"))
        print("separate", {n: scope[n] for n in sorted(scope.keys() - originals)})
        extra = json.loads((root / "probes.json").read_text())
        print("extra refusals", [r["case"] for r in extra
              if r["strict"]["exit"] and not r["strict"]["published"]])
    for case in json.loads((ROOT / "services.json").read_text()):
        print(case["case"], case["strict"], "stock", case["stock"],
              [(r["side"], r["exit"], r["stdout"], r["stderr"]) for r in case["runs"]])
    runs = json.loads((project / "verification/replay/launches.json").read_text())["rows"]
    print("groups, processes, binaries", len(runs), sum(len(r["ns"]) for r in runs.values()),
          len({r["sha256"] for r in runs.values()}))
    for key, row in runs.items():
        if "/fib/" in key:
            print(key, row["bytes"], median(row["ns"]) / 1e6, row["sha256"][:12])
    size = json.loads((project / "verification/replay/fib.json").read_text())["kernel_bytes"][0]
    with ZipFile(ROOT.parent / "original/Yggdrasil-yg2-replay.zip") as z:
        prefix = "Yggdrasil-yg2-replay/observations/"
        for row in json.loads(z.read(prefix + "lexical.json"))["rows"]:
            print("graph", row, f"{1 - row['bytes']/size:.2%}")
        for row in json.loads(z.read(prefix + "lexical-launch.json")):
            print("execution", row["case"], row["side"], row["fixed"], row["exit"],
                  row["executable_bytes"], row["stdout"].strip())


if __name__ == "__main__":
    main()
