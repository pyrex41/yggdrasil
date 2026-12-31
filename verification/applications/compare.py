#!/usr/bin/env python3
"""Check full/reduced application records and primitive contracts.

The JSON records are deliberately treated as untrusted input. Missing fields,
duplicate sides, malformed records and unexpected cases fail closed.
"""
from __future__ import annotations
import argparse, json, sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
PORT = ROOT / "verification/foundations/port.json"
OBSERVABLE = ("exit", "stdout", "stderr", "stdin_sha256", "user_sha256")
REQUIRED = ("case", "side", "exit", "stdout", "stderr", "stdin_sha256", "user_sha256", "two_runs_identical")

def load_records(path: Path):
    rows = json.loads(path.read_text())
    if not isinstance(rows, list) or not rows:
        raise ValueError(f"{path}: expected a non-empty JSON array")
    grouped = {}
    for row in rows:
        if not isinstance(row, dict) or any(k not in row for k in REQUIRED):
            raise ValueError(f"{path}: malformed record")
        if row["side"] not in ("full", "slice"):
            raise ValueError(f"{path}: invalid side {row['side']!r}")
        key = row["case"]
        if key in grouped and row["side"] in grouped[key]:
            raise ValueError(f"{path}: duplicate {key}/{row['side']}")
        grouped.setdefault(key, {})[row["side"]] = row
    if any(set(v) != {"full", "slice"} for v in grouped.values()):
        raise ValueError(f"{path}: every case needs full and slice records")
    return grouped

def compare(path: Path):
    grouped = load_records(path)
    if set(grouped) != {"exports-only", "fib", "hello", "macro-only", "symbolic", "tables"}:
        raise ValueError("expected all six strict cases")
    failures = []
    for case, pair in sorted(grouped.items()):
        full, reduced = pair["full"], pair["slice"]
        if not full["two_runs_identical"] or not reduced["two_runs_identical"]:
            failures.append(f"{case}: repeated execution was unstable")
        for field in OBSERVABLE:
            if full[field] != reduced[field]:
                failures.append(f"{case}: {field} differs")
    if failures:
        raise ValueError("\n".join(failures))
    print(f"application correspondence: {len(grouped)} cases passed ({path})")

def contracts():
    data = json.loads(PORT.read_text())
    p = data.get("observed_primitives")
    if not isinstance(p, dict) or len(p) != 31:
        raise ValueError("port inventory must contain exactly 31 primitives")
    for name, binding in p.items():
        if not isinstance(name, str) or not isinstance(binding, list) or len(binding) != 2:
            raise ValueError(f"invalid primitive contract for {name!r}")
        if not isinstance(binding[0], str) or not isinstance(binding[1], int) or binding[1] < 0:
            raise ValueError(f"invalid primitive contract for {name!r}")
    print(f"primitive contract inventory: {len(p)} name/arity pairs passed")

def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("results", type=Path)
    args = ap.parse_args()
    contracts()
    compare(args.results)

if __name__ == "__main__":
    try: main()
    except (OSError, ValueError, json.JSONDecodeError) as exc:
        print(f"application check refused: {exc}", file=sys.stderr)
        raise SystemExit(2)
