"""Verify the frozen audit and compare observation tuples, including failures."""
import hashlib
import json
from pathlib import Path
import tarfile
import zipfile

root = Path(__file__).resolve().parent
original = root / "original"


def require(ok, label):
    if not ok:
        raise ValueError(label)


def manifest(path):
    rows = [line.split("  ", 1) for line in path.read_text().splitlines()]
    return {name: digest for digest, name in rows}


def check(data, digest, name):
    require(hashlib.sha256(data).hexdigest() == digest, name)


for name, digest in manifest(original / "SHA256SUMS").items():
    check((original / name).read_bytes(), digest, name)
audit = original / "source-audit.sha256"
entries = manifest(audit)
require(len(entries) == 467, "audit count")
for archive, count in (("tree.tar.gz", 460), ("tree.local.tar.gz", 467)):
    path = original / archive
    if count == 467:
        if not path.exists():
            print("Full local audit unavailable, verifying portable subset")
            continue
        check(path.read_bytes(), manifest(original / "local.sha256")[archive], archive)
    with tarfile.open(path) as tree:
        require(len(tree.getmembers()) == count, archive)
        for name, digest in entries.items():
            if count == 460 and name.startswith(".claude/tracking/"):
                continue
            check(tree.extractfile(name).read(), digest, name)

mac = root / "mac"
with zipfile.ZipFile(original / "Yggdrasil-yg2-replay.zip") as archive:
    prefix = "Yggdrasil-yg2-replay/"
    for name in ("beta-capture.patch", "observations/source-audit.sha256"):
        require(archive.read(prefix + name) == (original / Path(name).name).read_bytes(), name)
    for path in (mac / "before").glob("*.json"):
        require(archive.read(prefix + "observations/" + path.name) == path.read_bytes(), path)

for phase in ("before", "after"):
    folder = mac / phase
    before = phase == "before"
    probes = json.loads((folder / "probes.json").read_text())
    require(len(probes) == 6 and all(p["strict"]["exit"] and not p["strict"]["published"]
                                     for p in probes), "strict probes")
    by_name = {row["case"]: row["slice"] for row in probes}
    require(by_name["deep"]["init-order"] == ("checked" if before else "checked-weak"), phase)
    if not before:
        for name in ("reflected", "published", "control", "arity"):
            require(by_name[name]["computed-names"] != "none", name)
    scope = (folder / "scope.txt").read_text().splitlines()
    require(len(scope) == 15 and ("escape checked" in scope) == before, phase)
    require(sum(" refused " in row for row in scope if not row.startswith("escape ")) == 7, scope)
    for fixed in (False, True):
        suffix = "fixed-results.json" if fixed else "results.json"
        for name, counts in (("ordinary-" + suffix, (9, 3, 1) if before else (10, 3, 0)),
                             ("strict-" + suffix, (6, 0, 0)),
                             ("fixed.json" if fixed else "paired.json",
                              (1, 2, 3) if before else (4, 2, 0))):
            rows = json.loads((folder / name).read_text())
            seen = set()
            totals = [0, 0, 0]
            for full, reduced in zip(rows[::2], rows[1::2], strict=True):
                require(full["case"] not in seen, name)
                seen.add(full["case"])
                require((full["side"], reduced["side"]) == ("full", "slice"), name)
                for key in ("case", "user_sha256", "stdin_sha256"):
                    require(full[key] == reduced[key], (name, key))
                different = any(full[k] != reduced[k] for k in ("exit", "stdout", "stderr"))
                totals[2 if different else int(bool(full["exit"]))] += 1
            require(tuple(totals) == counts, (name, totals))
            print(phase, name, *totals)

services = json.loads((mac / "services.json").read_text())
require({r["case"] for r in services} == {"arithmetic", "dictionary", "input", "list"},
        "service controls")
for record in services:
    left, right = record["runs"]
    require(all((row["exit"], row["stdout"], row["stderr"]) == (0, "ok", "")
                for row in (left, right)), record["case"])
    require(left["user_sha256"] == right["user_sha256"] and
            left["stdin_sha256"] == right["stdin_sha256"], record["case"])
    require((record["strict"] == "checked") == (record["case"] == "arithmetic"),
            record["case"])
