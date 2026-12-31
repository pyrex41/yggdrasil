#!/usr/bin/env python3
"""Bounded negative corpus for the executable deletion checker.

Each row is evaluated in a fresh Shen process.  This keeps a malformed
certificate from contaminating subsequent cases and puts a hard timeout on
the checker.  The corpus intentionally exercises both syntax and semantic
guards in checker/direct.shen.
"""
from __future__ import annotations

import json
import os
import subprocess
import tempfile
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
HOST = os.environ.get("YGGDRASIL_HOST", "shen-jit")
TIMEOUT = 10

FULL = "[[1 [call 2 arg]] [2 [zero arg [lit 7] [call 1 arg]]] [3 arg]]"
GOOD = "[[1 [call 2 arg]] [2 [zero arg [lit 7] [call 1 arg]]]]"
ROOT_CALL = "[call 1 arg]"
KEEP = "[1 2]"

CASES = [
    ("baseline", True, FULL, GOOD, ROOT_CALL, KEEP),
    ("missing-retained-row", False, FULL, "[[1 [call 2 arg]]]", ROOT_CALL, "[1]"),
    ("changed-body", False, FULL, "[[1 [lit 8]] [2 [zero arg [lit 7] [call 1 arg]]]]", ROOT_CALL, KEEP),
    ("deleted-root", False, FULL, GOOD, "[call 3 arg]", KEEP),
    ("keep-omits-call-target", False, FULL, GOOD, ROOT_CALL, "[1]"),
    ("dynamic-eval", False, FULL, "[[1 [eval arg]]]", ROOT_CALL, "[1]"),
    ("duplicate-full-id", False, "[[1 arg] [1 arg]]", "[[1 arg]]", "arg", "[1]"),
    ("negative-id", False, "[[-1 arg]]", "[[-1 arg]]", "arg", "[-1]"),
    ("non-numeric-id", False, "[[x arg]]", "[[x arg]]", "arg", "[x]"),
    ("malformed-row", False, "[[1 arg] 2]", "[[1 arg]]", "arg", "[1]"),
]


def run_case(name: str, expected: bool, full: str, reduced: str, root: str, keep: str) -> dict:
    # `yc.accept?` is pure, so the only output is an explicit verdict marker.
    expr = (
        f'(load "{(ROOT / "checker/direct.shen").as_posix()}") '
        f'(if (= {str(expected).lower()} (yc.accept? {full} {reduced} {root} {keep})) '
        f'(output "PASS {name}\\n") '
        f'(simple-error "DISPOSITION {name}"))'
    )
    try:
        p = subprocess.run([HOST, "eval", "-e", expr], cwd=ROOT,
                           capture_output=True, text=True, timeout=TIMEOUT)
        ok = p.returncode == 0 and f"PASS {name}" in p.stdout
        return {"name": name, "expected": expected, "passed": ok,
                "returncode": p.returncode, "stdout": p.stdout[-400:],
                "stderr": p.stderr[-400:]}
    except subprocess.TimeoutExpired as exc:
        return {"name": name, "expected": expected, "passed": False,
                "timeout": True, "stdout": str(exc.stdout)[-400:] if exc.stdout else ""}


def main() -> int:
    results = [run_case(*case) for case in CASES]
    failed = [r for r in results if not r["passed"]]
    report = {"host": HOST, "timeout_seconds": TIMEOUT, "cases": results,
              "passed": not failed}
    out = Path(os.environ.get("MUTATION_REPORT", "")) if os.environ.get("MUTATION_REPORT") else None
    if out:
        out.write_text(json.dumps(report, indent=2) + "\n")
    for r in results:
        print(f"{'PASS' if r['passed'] else 'FAIL'} {r['name']}")
    return 0 if not failed else 1


if __name__ == "__main__":
    raise SystemExit(main())
