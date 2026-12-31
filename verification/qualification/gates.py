"""Report the open theorem ledger. No v2 semantic verifier exists yet."""
import argparse
from pathlib import Path
import re

args = argparse.ArgumentParser()
args.add_argument("--refinement", action="store_true")
options = args.parse_args()
text = (Path(__file__).resolve().parents[1] / "ledger.md").read_text()
rows = re.findall(r"^\|(T\d\d)\|([^|]+)\|", text, re.MULTILINE)
if [r[0] for r in rows] != ["T%02d" % i for i in range(1, 19)]:
    raise SystemExit("REFUSED incomplete theorem inventory")
for goal, description in rows:
    if not options.refinement or goal in ("T16", "T17"):
        print("UNKNOWN", goal, "fib symbolic", description)
print("DEFERRED machine code")
raise SystemExit("UNKNOWN no executable semantic acceptance theorem or independent qualification")
