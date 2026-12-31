"""One experimental certificate profile. Does not accept arbitrary programs."""
import os
from pathlib import Path
import shutil
import subprocess
import sys
import json

from inventory import HERE, PROFILE, ROOT, candidates, decode, export, hashes, require, shen

CONTROLS = json.loads((HERE / "controls.json").read_text())
RULE = "adjacent-natural-overwrite/v1"
SLOT = "shen.*gensym*"


def control(files, name):
    pinned = CONTROLS[name]
    require(hashes(files) == pinned["files"] and PROFILE == pinned["profile"], "reference")
    rows = decode(files, name)
    require(len(rows) == pinned["actions"] and not candidates(rows), "control inventory")
    return rows


def positive(base, rows):
    # Plant a discarded write before the existing initialization of the same cell.
    start, _, kind = rows[5]
    require(kind == "write shen.*gensym* 0", "wrong slot")
    data = base["kernel.kl"]
    return {**base, "kernel.kl": data[:start-4] + b"(do (set shen.*gensym* 7) " +
            data[start-4:-2] + b")\n\n"}


def certificate(full, reduced, rows, steps):
    return dict(profile=PROFILE, rule=RULE, full=hashes(full), reduced=hashes(reduced),
                slot=SLOT, spans=rows[5:7], steps=steps, final="all")


def propose(full):
    rows = decode(full, "fib")
    require(candidates(rows) == [(5, 6)], "no supported candidate")
    a, b, first = rows[5]
    second = rows[6][2]
    # Only decoded, allowlisted terms reach Shen source construction.
    require((first, second) == ("write shen.*gensym* 7", "write shen.*gensym* 0"), "slot")
    plan = shen(HERE, f"(yb.propose [[{first}] [{second}]])")
    steps = next(line.split()[1:] for line in plan if line.startswith("PLAN "))
    require(steps == ["drop", "keep"], "unsupported plan")
    data = full["kernel.kl"]
    reduced = {**full, "kernel.kl": data[:a-4] + data[b+1:-3] + data[-2:]}
    return reduced, certificate(full, reduced, rows, steps)


def verify(full, reduced, witness):
    # No reliance on producer-selected bytes, offsets, profile, or terminal demand.
    original = control(reduced, "fib")
    require(full == positive(reduced, original) and list(full) == list(reduced), "unsupported edit")
    rows = decode(full, "fib")
    require(candidates(rows) == [(5, 6)], "intervening effect")
    a, b, first = rows[5]
    c, _, second = rows[6]
    require(c == b+5 and first == "write shen.*gensym* 7" and second == original[5][2],
            "not an adjacent overwrite")
    require(json.dumps(witness, sort_keys=True) ==
            json.dumps(certificate(full, reduced, rows, ["drop", "keep"]), sort_keys=True), "wrong proposition")
    raw = full["kernel.kl"]
    require(raw[a-4:a] == b"(do " and raw[-3:] == b")\n\n" and
            raw[:a-4] + raw[b+1:-3] + raw[-2:] == reduced["kernel.kl"], "unrelated bytes")
    steps = " ".join(witness["steps"])
    expr = f"(yb.verify [[{first}] [{second}]] [{steps}])"
    require("ACCEPT" in shen(HERE, expr), "native replay")
    return rows


def mutations(full, reduced, proof):
    def reject(label, f=full, r=reduced, p=proof):
        try:
            verify(f, r, p)
        except ValueError:
            print("rejected", label)
            return
        raise AssertionError(label)

    require("REFUSE" in shen(HERE, "(yb.verify [[write x 7] [write x 0]] [drop drop])"),
            "native mutation accepted")
    reject("order", dict(reversed(list(full.items()))))
    reject("trailing form", {**full, "fib.kl": full["fib.kl"] + b"(extra)"})
    reject("reduced value", r={**reduced, "kernel.kl": reduced["kernel.kl"].replace(
        b"(set shen.*gensym* 0)", b"(set shen.*gensym* 9)")})
    for label, replacement in [("altered literal", b"8"), ("effectful rhs", b"(f)")]:
        modified = {**full, "kernel.kl": full["kernel.kl"].replace(
            b"(set shen.*gensym* 7)", b"(set shen.*gensym* " + replacement + b")")}
        reject(label, modified, p={**proof, "full": hashes(modified)})
    read = full["kernel.kl"].replace(b"(do (set shen.*gensym* 0)",
        b"(do (value shen.*gensym*) (do (set shen.*gensym* 0)")[:-2] + b")\n\n"
    modified = {**full, "kernel.kl": read}
    reject("intervening read", modified, p={**proof, "full": hashes(modified)})
    for field, value in [("profile", "interactive"), ("final", "none"), ("rule", "delete"),
                         ("steps", ["keep", "drop"]), ("spans", []), ("slot", "alias")]:
        reject(field, p={**proof, field:value})


def hol(work, inputs, proof):
    for name, (files, rows) in inputs.items():
        (work / (name + ".kl")).write_bytes(files["kernel.kl"])
        (work / (name + ".spans")).write_text("".join(f"{a} {b} {k}\n" for a,b,k in rows))
    (work / "steps").write_text(" ".join(proof["steps"]) + "\n")
    for script in [HERE.parent / "hol4/bootScript.sml", HERE / "windowScript.sml",
                   HERE / "artifactScript.sml"]:
        shutil.copy(script, work)
    subprocess.run([os.environ["HOLMAKE"], "-j1", "artifactTheory.uo"], cwd=work,
                   timeout=120, check=True)


def main(cli, work):
    work.mkdir()
    inputs = {}
    for name in CONTROLS:
        files = export(cli, name, work / name)
        inputs[name] = files, control(files, name)
    reduced, rows = inputs["fib"]
    require(inputs["symbolic"][1] == rows, "controls differ")
    with (work / "actions.jsonl").open("w") as log:
        for index, (a, b, kind) in enumerate(rows):
            action = dict(index=index, start=a, end=b, operation=kind,
                          form=reduced["kernel.kl"][a:b].decode("ascii"))
            print(json.dumps(action), file=log)
    full = positive(reduced, rows)
    reduced, witness = propose(full)
    # Round-trip the inert witness before use.
    path = work / "certificate.json"
    path.write_text(json.dumps(witness, indent=2) + "\n")
    proof = json.loads(path.read_text())
    inputs["positive"] = full, verify(full, reduced, proof)
    mutations(full, reduced, proof)
    hol(work, inputs, proof)
    for side, files in [("full", full), ("slice", reduced)]:
        dest = work / "inputs/fib" / side
        dest.mkdir(parents=True)
        for name, data in files.items():
            (dest / name).write_bytes(data)
    print("CHECKED experimental adjacent write only")


if __name__ == "__main__":
    main(*(Path(arg).resolve() for arg in sys.argv[1:]))
