"""Replay ordered deletion AFTER the unproved initializer intervention."""
from hashlib import sha256
import json
import os
from pathlib import Path
import shutil
import subprocess
import tempfile

from candidate import audit_cut, compare_rows, intermediate, registrations, restore, retain_metadata, slices
from decode import require
from boot_paths import conditional

HERE = Path(__file__).resolve().parent


def audit(before, after, negative=False):
    with tempfile.TemporaryDirectory() as tmp:
        work = Path(tmp)
        for theory in ("deletion", "validation", "bundle"):
            shutil.copyfile(HERE.parent / "hol4" / (theory + "Script.sml"), work / (theory + "Script.sml"))
        (work / "full.kl").write_bytes(before)
        (work / "reduced.kl").write_bytes(after)
        proc = subprocess.run([os.environ.get("HOLMAKE", "Holmake"), "-j1", "bundleTheory.uo"],
                              cwd=work, timeout=120, stdout=subprocess.PIPE, stderr=subprocess.STDOUT)
        if negative:
            require(proc.returncode != 0 and b"insertion, reorder or changed body" in proc.stdout,
                    "expected changed-body refusal")
        else:
            require(proc.returncode == 0 and (work / "bundleTheory.uo").is_file(),
                    proc.stdout[-600:])


def native_ordered(before, after, witness, refusal=None):
    with tempfile.TemporaryDirectory() as tmp:
        work = Path(tmp)
        shutil.copyfile(HERE / "ordered.shen", work / "ordered.shen")
        for path, data in [("before", before), ("after", after), ("witness", witness)]:
            (work / path).write_bytes(data)
        proc = subprocess.run(
            [os.environ.get("YGGDRASIL_HOST", "shen-jit"), "eval", "-l", HERE / "bytes.shen",
             "-e", '(do (load "ordered.shen") (yo.files))'],
            cwd=work, timeout=30, stdout=subprocess.PIPE, stderr=subprocess.STDOUT)
    if refusal:
        require(proc.returncode and refusal in proc.stdout, "unexpected native refusal")
    else:
        require(not proc.returncode and proc.stdout.splitlines()[-1:] == [b"ordered-deletion"],
                "native deletion replay")


def build(name, full, ordinary, application, reject, hol):
    candidate, record = restore(full, retain_metadata(full, ordinary), application)
    record["ordinary_bytes"] = len(ordinary)
    expected = json.loads((HERE / "boot-paths.json").read_text())
    for label, kernel in (("full", full), (name, candidate)):
        report = conditional(kernel, application)
        for field in ("external", "definitions", "guarded_body_sha256"):
            require(report.pop(field) == expected[field], "conditional closure drift")
        require(report == expected[label], "registration or delayed-site drift")
    before = intermediate(full, candidate)
    require(len(candidate) <= len(full)//2, "experimental size regression")
    record["intermediate_bytes"] = len(before)
    record["unresolved_dynamic"] = audit_cut(full, candidate)
    record["lambda_registrations"] = registrations(candidate)
    kept = slices(candidate)
    witness = bytes(75 if f in kept else 68 for f in slices(before))
    require(witness == (HERE / "ordered.witness").read_bytes(), "deletion set changed")
    native_ordered(before, candidate, witness)
    native_ordered(full, candidate, witness, b"wrong ordered witness")
    native_ordered(before, candidate, witness[:-1], b"wrong ordered witness")
    native_ordered(before, candidate, witness + b"K", b"wrong ordered witness")
    native_ordered(before, candidate, witness[:-1] + b"?", b"wrong ordered witness")
    swapped = candidate.replace(b"shen.*sigf*", b"shen.*sigx*", 1)
    require(swapped != candidate, "missing mutation target")
    native_ordered(before, swapped, witness, b"changed bytes")
    record["intermediate_sha256"] = sha256(before).hexdigest()
    record["witness_sha256"] = sha256(witness).hexdigest()
    require(record == json.loads((HERE / "candidates.json").read_text())[name], "candidate drift")
    # A real error-path rewrite, a swapped row, and a deleted direct callee.
    reject(compare_rows, full, ordinary)
    rows = list(slices(candidate).values())
    reject(compare_rows, full, b"".join([rows[1], rows[0], *rows[2:]]))
    reject(audit_cut, full, candidate.replace(slices(candidate)[b"shen.app"], b""))
    if hol:
        audit(before, candidate)
        # An attempt to claim the whole transformation by deletion must fail.
        audit(full, candidate, negative=True)
    print(name, "candidate", len(candidate), "bytes", record["deleted"], "deleted",
          len(record["unresolved_dynamic"]), "dynamic sites", "boot UNKNOWN")
    return candidate
