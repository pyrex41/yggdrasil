"""Reconstruct both applications and audit their exact dispatch inventories."""
import json
import os
import subprocess
import sys
import tempfile
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
FOUND = ROOT / "verification" / "foundations"
sys.path.insert(0, str(FOUND))
sys.path.insert(0, str(Path(__file__).parent))
from candidate_audit import build  # noqa: E402
from replay import capture  # noqa: E402
from analyze import all_sites  # noqa: E402


def reject(fn, *args, **kwargs):
    try:
        fn(*args, **kwargs)
    except ValueError:
        return
    raise AssertionError("negative reconstruction case was accepted")


def main():
    controls = json.loads((ROOT / "verification/boot/controls.json").read_bytes())
    with tempfile.TemporaryDirectory() as temp:
        cli = Path(temp) / "yg"
        subprocess.run(["go", "build", "-o", cli, "."], cwd=ROOT, check=True,
                       timeout=180)
        for name, source in (("fib", "tests/fib.shen"),
                             ("symbolic", "experiments/observers/symbolic.shen")):
            out = Path(temp) / name
            subprocess.run([cli, "shake", source, out, "--no-shake", "--host", "builtin"],
                           cwd=ROOT, check=True, timeout=120, stdout=subprocess.DEVNULL)
            files = capture(out, [row[0] for row in controls[name]["files"]])
            app = files[name + ".kl"]
            ordinary = Path(temp) / ("ordinary-" + name)
            subprocess.run([cli, "shake", source, ordinary, "--host", "builtin"],
                           cwd=ROOT, check=True, timeout=120, stdout=subprocess.DEVNULL)
            proposed = capture(ordinary, files)
            candidate = build(name, files["kernel.kl"], proposed["kernel.kl"],
                              app, reject, False)
            sites = all_sites(candidate, app)
            expected = json.loads((FOUND / "candidates.json").read_bytes())[name]["unresolved_dynamic"]
            actual = [[row["caller"], row["offset"], row["arity"]] for row in sites]
            if sorted(actual, key=lambda x: (x[1], x[0], x[2])) != sorted(expected, key=lambda x: (x[1], x[0], x[2])):
                raise AssertionError(f"{name}: dispatch ledger drift")
            prior = json.loads((FOUND.parent / "preservation/ledger.json").read_bytes())[name]
            if sorted((x["offset"], x["end"], x["expression"], x["artifact"]) for x in sites) != sorted(
                    (*x["span"], x["context"], prior["candidate"]) for x in prior["dynamic"]):
                raise ValueError("dispatch span drift")
            if len(sites) != 15:
                print(name, "computed sites", len(sites), "offsets", [row["offset"] for row in sites])
                raise AssertionError(f"{name}: expected 15 computed sites, got {len(sites)}")
            print(name, "computed sites", len(sites), "offsets",
                  [row["offset"] for row in sites])


if __name__ == "__main__":
    main()
