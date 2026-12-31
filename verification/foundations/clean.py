"""Reconstruct only the three recorded source inventories and rerun locally."""
from hashlib import sha256
import os
from pathlib import Path
import subprocess
import tempfile

HERE = Path(__file__).resolve().parent
ROOT = HERE.parents[1]
INVENTORIES = [ROOT / "research/current.sha256", HERE.parent / "next-evidence.sha256",
               HERE / "SHA256SUMS"]


def replay():
    with tempfile.TemporaryDirectory() as directory:
        dest = Path(directory)
        for manifest in INVENTORIES:
            base = HERE if manifest.parent == HERE else ROOT
            for line in manifest.read_text().splitlines():
                digest, name = line.split("  ", 1)
                source = (base / name).resolve()
                target = dest / source.relative_to(ROOT)
                raw = source.read_bytes()
                if sha256(raw).hexdigest() != digest:
                    raise ValueError("source drift: " + name)
                target.parent.mkdir(parents=True, exist_ok=True)
                target.write_bytes(raw)
        check = dest / HERE.relative_to(ROOT)
        subprocess.run(["make", "check"], cwd=check, check=True, timeout=360)
        if os.environ.get("PREPARED_JIT_024"):
            run = subprocess.run(["make", "-s", "experiment"], cwd=check,
                                 stdout=subprocess.PIPE, stderr=subprocess.STDOUT,
                                 timeout=600, check=True)
            if run.stdout != (check / "experiment.txt").read_bytes():
                raise ValueError("experiment record changed")
            print("isolated experiment record matches")


if __name__ == "__main__":
    replay()
