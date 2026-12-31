"""Run in the repo root against a fresh strict observer directory."""
import json
from pathlib import Path
import subprocess
import sys

root = Path(sys.argv[1])
for name in ('fib', 'symbolic'):
    timings = []
    for _ in range(12):
        result = subprocess.run([sys.executable, 'verification/closure.py',
                                 root / 'bundles' / name / 'full', name],
                                check=True, capture_output=True, timeout=15)
        row = json.loads(result.stdout)
        timings.append([row.pop('graph_ns'), row.pop('traversal_ns')])
        if len(timings) == 1:
            reference = row
        elif reference != row:
            raise ValueError('unstable closure')
    row['graph_and_traversal_ns'] = timings
    (Path(sys.argv[2]) / (name + '-closure.json')).write_text(json.dumps(row, indent=1)+'\n')
