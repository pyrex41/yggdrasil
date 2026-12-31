"""Overapproximate lexical mentions on pinned writer output for diagnosis only."""
import collections
import hashlib
import json
import re
import sys
import time
from pathlib import Path


def tokens(raw):
    return set(re.findall(rb'[^\s()"]+', re.sub(rb'"[^"]*"', b' ', raw)))


def walk(edges, roots):
    parent = dict.fromkeys(sorted(roots))
    work = collections.deque(parent)
    while work:
        name = work.popleft()
        for child in sorted(edges[name]):
            if child not in parent:
                parent[child] = name
                work.append(child)
    return parent


def study(root, case):
    kernel = (root / 'kernel.kl').read_bytes()
    app = (root / (case + '.kl')).read_bytes()
    start = time.perf_counter_ns()
    rows = {r.split(None, 2)[1]: r for r in re.split(rb'(?m)(?=^\(defun )', kernel)[1:]}
    if len(rows) != 739:
        raise ValueError('expected pinned full export')
    edges = {name: tokens(row) & rows.keys() for name, row in rows.items()}
    boot = {b'shen.initialise'}
    user = tokens(app) & rows.keys()
    built = time.perf_counter_ns()
    parents = walk(edges, boot | user)
    end = time.perf_counter_ns()
    kept = b''.join(v for k, v in rows.items() if k in parents)
    return dict(case=case, graph_ns=built-start, traversal_ns=end-built,
                roots=sorted(k.decode() for k in user),
                boot_direct=sorted(k.decode() for k in edges[b'shen.initialise']),
                boot_transitive=len(walk(edges, boot)), app_only=len(walk(edges, user)),
                retained=len(parents), bytes=len(kept), sha256=hashlib.sha256(kept).hexdigest(),
                dropped=[k.decode() for k in rows if k not in parents],
                parent={k.decode(): v.decode() if v else None for k, v in parents.items()})


if __name__ == '__main__':
    print(json.dumps(study(Path(sys.argv[1]), sys.argv[2]), indent=1))
