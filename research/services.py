"""Separate held-out service controls. Run after preparing the observer builder."""
import json
import os
from pathlib import Path
import subprocess
import sys

root = Path(__file__).resolve().parent
sys.path.insert(0, str(root.parent / "experiments/observers"))
import standalone as driver

cli, driver.src, driver.output = map(lambda x: Path(x).resolve(), sys.argv[1:])
driver.runtime = driver.src / "build/runtime"
driver.jit = Path(os.environ["YGGDRASIL_HOST"]).resolve()
driver.fixtures = root / "services"
driver.inputs = driver.output / "inputs"
driver.output.mkdir()
records = []
for path in sorted(driver.fixtures.glob("*.shen")):
    case = path.stem
    data = path.with_suffix(".stdin")
    stock = subprocess.run([driver.jit, "script", path], capture_output=True,
                           input=data.read_bytes() if data.exists() else b"", timeout=30, check=True)
    if stock.stdout != b"ok" or stock.stderr:
        raise ValueError(case)
    bundle = driver.output / case
    strict = subprocess.run([cli, "shake", "--strict", path, bundle],
                            capture_output=True, text=True, timeout=90)
    if strict.returncode:
        if bundle.exists() or "unsupported" not in strict.stderr:
            raise ValueError(strict.stderr)
    else:
        subprocess.run([cli, "verify", bundle], check=True, timeout=90)
    sides = []
    for side in ("full", "slice"):
        out = driver.inputs / case / side
        out.mkdir(parents=True)
        flags = ["--no-shake"] if side == "full" else []
        subprocess.run([cli, "shake", path, out, "--host", "builtin", *flags],
                       check=True, timeout=90)
        row = driver.run((case, side, False))
        row["bytes"] = (out / "kernel.kl").stat().st_size
        sides.append(row)
    for key in ("user_sha256", "stdin_sha256"):
        if sides[0][key] != sides[1][key]:
            raise ValueError((case, key))
    records.append(dict(case=case, stock="ok", strict=strict.stderr.strip() if strict.returncode
                        else "checked", runs=sides))
    (driver.output / "services.json").write_text(json.dumps(records, indent=2) + "\n")
