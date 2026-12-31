"""Trusted canonical full exports only. No user file is evaluated as code."""
from hashlib import sha256
from pathlib import Path
import json
import os
import subprocess
import tempfile

HERE = Path(__file__).resolve().parent
ROOT = HERE.parents[1]
PROFILE = "43.9/JIT-0.24/closed-sequential-total-global-writes"
HEADER = b"(defun shen.initialise () "


def require(cond, reason):
    if not cond:
        raise ValueError(reason)


def shen(root, expression):
    result = subprocess.run(
        [os.environ["YGGDRASIL_HOST"], "eval", "-l", HERE.parent / "shen/literal.shen",
         "-e", f'(do (load "{HERE}/decode.shen") {expression})'],
        cwd=root, timeout=60, check=True, capture_output=True, text=True)
    return result.stdout.splitlines()


def ordered(root, name):
    names = ["yggdrasil.manifest", "yggdrasil.manifest.txt", "kernel.kl", name + ".kl"]
    require(not root.is_symlink() and sorted(p.name for p in root.iterdir()) == sorted(names),
            "unexpected bundle inventory")
    result = {}
    for filename in names:
        p = root / filename
        require(not p.is_symlink() and p.is_file() and p.stat().st_size <= 400000, filename)
        result[filename] = p.read_bytes()
    return result


def hashes(files):
    return [[name, len(data), sha256(data).hexdigest()] for name, data in files.items()]


def decode(files, name):
    data = files["kernel.kl"]
    start = data.index(HEADER) + len(HEADER)
    require(data.count(HEADER) == 1 and data.isascii(), "initializer")
    # Parse a private copy of exactly the bytes already bound by the caller.
    with tempfile.TemporaryDirectory() as tmp:
        for key, value in files.items():
            (Path(tmp) / key).write_bytes(value)
        lines = shen(tmp, f'(yb.bundle "{name}.kl")')
    require(lines[-1] == "done", "incomplete Shen decode")
    rows = []
    for line in lines:
        if line.startswith("SPAN "):
            _, a, b, kind = line.split(" ", 3)
            a, b = int(a), int(b)
            raw = data[a:b]
            if kind != "opaque":
                op, key, *value = kind.split()
                expected = f'(set {key} {value[0]})' if op == "write" else f'(value {key})'
                require(expected.encode() == raw, "noncanonical literal")
            rows.append((a, b, kind))
    # Rebuild the complete spine including every delimiter from the ordered forms.
    cursor = start
    parts = [data[:start]]
    for i, (a, b, _) in enumerate(rows):
        prefix = b"(do " if i < len(rows)-1 else b""
        require(a == cursor + len(prefix) and a < b, "gap")
        parts.extend([prefix, data[a:b], b" " if prefix else b""])
        cursor = b + bool(prefix)
    parts.append(b")" * len(rows) + b"\n\n")
    require(b"".join(parts) == data, "round trip")
    return rows


def candidates(rows):
    pending = {}
    found = []
    for i, (_, _, kind) in enumerate(rows):
        if kind == "opaque":
            pending.clear()
            continue
        op, key, *_ = kind.split()
        if op == "read":
            pending.pop(key, None)
        else:
            if key in pending:
                found.append((pending[key], i))
            pending[key] = i
    return found


def export(cli, name, dest):
    src = {"fib": "tests/fib.shen", "symbolic": "experiments/observers/symbolic.shen"}[name]
    subprocess.run([cli, "shake", src, dest, "--no-shake", "--host", "builtin"],
                   cwd=ROOT, check=True, timeout=90, stdout=subprocess.DEVNULL)
    return ordered(dest, name)


if __name__ == "__main__":
    import sys
    result = {}
    for name in ("fib", "symbolic"):
        with tempfile.TemporaryDirectory() as tmp:
            files = export(Path(sys.argv[1]).resolve(), name, Path(tmp) / name)
        rows = decode(files, name)
        require(not candidates(rows), "review newly exposed candidates")
        result[name] = dict(files=hashes(files), profile=PROFILE, actions=len(rows),
                            writes=sum(r[2].startswith("write ") for r in rows),
                            candidates=[], saved_bytes=0)
        if name == "fib":
            reference = rows
        require(reference == rows, "separate inventories required")
    print(json.dumps(result, indent=2))
