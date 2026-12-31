"""Measure fresh processes from the two observer-images output directories."""
import hashlib
import json
import os
import platform
import random
import statistics
import subprocess
import sys
import time
from pathlib import Path

env = {k: v for k, v in os.environ.items() if not k.startswith('SHEN_JIT_')}
rows = {}
jobs = {}
for profile, directory in zip(('ordinary', 'strict'), sys.argv[1:], strict=True):
    root = Path(directory).resolve()
    for policy, prefix in [('build', ''), ('fixed', 'fixed-')]:
        records = json.loads((root / (prefix + 'results.json')).read_text())
        if len(records) != (26 if profile == 'ordinary' else 12):
            raise ValueError('incomplete observer suite')
        for record in records:
            case, side = record['case'], record['side']
            key = '/'.join((profile, policy, case, side))
            exe = root / policy / case / side / 'app'
            data = Path('tests') / (case + '.stdin')
            stdin = data.read_bytes() if data.exists() else b''
            if key in jobs or hashlib.sha256(stdin).hexdigest() != record['stdin_sha256']:
                raise ValueError(key)
            jobs[key] = (exe, stdin, record)
            rows[key] = dict(bytes=exe.stat().st_size, sha256=hashlib.sha256(exe.read_bytes()).hexdigest(), ns=[])

rng = random.Random(439)
order = sorted(jobs)
for _ in range(30):
    rng.shuffle(order)
    for key in order:
        exe, data, expected = jobs[key]
        start = time.perf_counter_ns()
        p = subprocess.run([exe], cwd=exe.parent, input=data, capture_output=True, timeout=10, env=env)
        elapsed = time.perf_counter_ns() - start
        if (p.returncode, p.stdout.decode(), p.stderr.decode()) != tuple(
                expected[k] for k in ('exit', 'stdout', 'stderr')):
            raise ValueError(key)
        rows[key]['ns'].append(elapsed)
for row in rows.values():
    row['median_ns'] = statistics.median(row['ns'])
print(json.dumps(dict(system=platform.platform(), cpu=platform.machine(), seed=439, rows=rows), indent=1))
