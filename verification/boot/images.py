"""Recheck the staged pair, then execute both link policies on a disposable builder."""
import json
import os
from pathlib import Path
import sys
import tempfile

from audit import verify
from inventory import ROOT, ordered, require, hashes
sys.path.insert(0, str(ROOT / "experiments/observers"))
import standalone as driver


def run(work, builder):
    files = [ordered(work / "inputs/fib" / side, "fib") for side in ("full", "slice")]
    proof = json.loads((work / "certificate.json").read_text())
    verify(*files, proof)
    driver.src = builder
    driver.runtime = builder / "build/runtime"
    driver.jit = Path(os.environ["YGGDRASIL_HOST"]).resolve()
    driver.fixtures = ROOT / "tests"
    rows = []
    with tempfile.TemporaryDirectory() as tmp:
        driver.output = Path(tmp)
        driver.inputs = driver.output / "inputs"
        for side, bundle in zip(("full", "slice"), files):
            dest = driver.inputs / "fib" / side
            dest.mkdir(parents=True)
            for name, data in bundle.items():
                (dest / name).write_bytes(data)
            for fixed in (False, True):
                row = driver.run(("fib", side, fixed))
                require((row["exit"], row["stdout"], row["stderr"]) ==
                        (0, "fib 20 = 6765\n", ""), row)
                require(row["kernel_sha256"] == hashes(bundle)[2][2], "kernel")
                rows.append(dict(forced=fixed, **row))
    require(len({r["user_sha256"]["fib.kl"] for r in rows}) == 1, "application")
    print(json.dumps(rows, indent=2))


if __name__ == "__main__":
    run(*(Path(arg).resolve() for arg in sys.argv[1:]))
