"""Inspect canonical Stage 1 initializer data without executing generated code."""
import os
import re
import subprocess
import tempfile
from pathlib import Path

root = Path(__file__).resolve().parents[2]
host = os.environ["YGGDRASIL_HOST"]


def registration(text, prefix):
    # Limit this probe to the pinned writer and its canonical quoted strings.
    if text.count(prefix) != 1:
        raise ValueError(f"ambiguous registration {prefix}")
    tail = text.split(prefix)[1]
    depth = 0
    for token in re.finditer(r'"[^"]*"|[()]', tail):
        if token[0] == '(':
            depth += 1
        elif token[0] == ')':
            depth -= 1
            if depth == 0:
                return tail[:token.end()]
    raise ValueError("unfinished registration")


def export(case, full, out, folder="experiments/observers"):
    out.mkdir(parents=True)
    entry = "yggdrasil.shake-full" if full else "yggdrasil.shake"
    # Bootstrap writes KLambda next to its input. Isolate each compilation.
    source = out.parent / (out.name + "-source") / f"{case}.shen"
    source.parent.mkdir()
    source.write_bytes((root / folder / source.name).read_bytes())
    subprocess.run([host, "eval", "-q", "-l", "yggdrasil.shen", "-e",
                    f'({entry} ["{source}"] "{out}")'], cwd=root, check=True,
                   stdout=subprocess.DEVNULL, timeout=60)
    manifest = (out / "yggdrasil.manifest.txt").read_text().splitlines()
    if "kernel-version=43.9" not in manifest:
        raise ValueError(manifest)
    if folder == "tests":
        return
    if case in ("branch", "forced-read", "helper-read"):
        return next(line for line in manifest if line.startswith("init-order="))
    init = (out / "kernel.kl").read_text().split("(defun shen.initialise ")[-1]
    macros = registration(init, "(set *macros* ")
    names = registration(init, "(put shen shen.external-symbols ")
    return macros == "()", names.count("(cons "), "(cons *macros* " in names


def generate(tmp):
    for case in ("exports-only", "macro-only", "tables", "dormant",
                 "branch", "forced-read", "helper-read"):
        dirs = [Path(tmp) / case / kind for kind in ("full", "slice")]
        pair = [export(case, i == 0, path) for i, path in enumerate(dirs)]
        if (dirs[0] / f"{case}.kl").read_bytes() != (dirs[1] / f"{case}.kl").read_bytes():
            raise ValueError("application changed")
        print(case, *pair)
        baseline = (["init-order=checked-weak"] * 2
                    if case in ("branch", "forced-read", "helper-read")
                    else [(False, 278, True)] * 2)
        if pair != baseline:
            raise ValueError(f"{case}: experimental behavior changed, review baseline")

if __name__ == "__main__":
    with tempfile.TemporaryDirectory() as tmp:
        generate(tmp)
