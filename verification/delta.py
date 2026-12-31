"""Inventory canonical 43.9 exports. Diagnostic only, never a proof decoder."""
import collections
import difflib
import hashlib
import json
import re
import sys
from pathlib import Path


def children(form):
    depth = 0
    start = None
    quoted = False
    for i, c in enumerate(form.strip()):
        if depth == 1 and not quoted:
            if c in b' \t\r\n)':
                if start is not None:
                    yield form[start:i]
                    start = None
            elif start is None:
                start = i
        if c == 34:
            quoted = not quoted
        elif not quoted:
            depth += (c == 40) - (c == 41)
    if depth or quoted:
        raise ValueError('unbalanced writer output')


def actions(init):
    _, _, _, body = children(init)
    while body.startswith(b'(do '):
        _, action, body = children(body)
        yield action
    yield body


def describe(action):
    fields = list(children(action))
    head = fields[0]
    if head == b'shen.initialise-arity-table':
        return 'arity'
    if head == b'put' and fields[2] == b'shen.external-symbols':
        return 'exports'
    if head == b'shen.set-lambda-form-entry':
        return 'lambda'
    if head == b'set':
        return {b'*macros*': 'macros', b'shen.*sigf*': 'signature'}.get(fields[1], 'global')
    return 'boot'


def inventory(root):
    kernel = (root / 'kernel.kl').read_bytes()
    spans = re.split(rb'(?m)(?=^\(defun )', kernel)
    if spans.pop(0):
        raise ValueError('unexpected header')
    rows = {}
    for span in spans:
        name = span.split(None, 2)[1].decode()
        if name in rows:
            raise ValueError(name)
        rows[name] = span
    init = rows.pop('shen.initialise')
    boot = list(actions(init))
    return rows, boot, len(init) - sum(map(len, boot)), len(kernel)


def report(full, reduced):
    a, x, p, m = inventory(full)
    b, y, q, n = inventory(reduced)
    if list(b) != [k for k in a if k in b]:
        raise ValueError('unexpected insertion or reorder')
    totals = collections.Counter()
    changes = []

    def record(kind, key, before, after, goal):
        totals[kind] += len(before) - len(after)
        if before != after:
            changes.append([kind, key, len(before), len(after), goal])

    for k, v in a.items():
        if k in b and b[k] != v and k != 'shen.f-error':
            raise ValueError(k)
        error = k == 'shen.f-error'
        record('error' if error else 'definition', k, v, b.get(k, b''), 'T13' if error else 'T05')
    totals['boot framing'] = p - q
    for tag, i, j, u, v in difflib.SequenceMatcher(None, x, y, autojunk=False).get_opcodes():
        if tag != 'equal':
            for side, start, items in [('full', i, x[i:j]), ('ordinary', u, y[u:v])]:
                for index, action in enumerate(items, start):
                    record(describe(action), [side, index, action.decode()],
                           action if side == 'full' else b'', action if side != 'full' else b'', 'T08')
    if sum(totals.values()) != m - n:
        raise ValueError('unaccounted bytes')
    manifests = {}
    for name in ('yggdrasil.manifest', 'yggdrasil.manifest.txt'):
        manifests[name] = list(difflib.unified_diff(
            (full / name).read_text().splitlines(), (reduced / name).read_text().splitlines()))
    if (full / 'fib.kl').read_bytes() != (reduced / 'fib.kl').read_bytes():
        raise ValueError('user mismatch')
    return dict(kernel_bytes=[m, n], definitions=[len(a)+1, len(b)+1],
                kernel_sha256=[hashlib.sha256((r/'kernel.kl').read_bytes()).hexdigest()
                               for r in (full, reduced)],
                actions=[len(x), len(y)], savings=totals, changes=changes, manifests_T03=manifests)


if __name__ == '__main__':
    print(json.dumps(report(*map(Path, sys.argv[1:])), indent=1))
