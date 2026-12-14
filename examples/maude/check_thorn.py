"""Check constructor rewrites against the original exports, without timings."""
import os
from pathlib import Path
import shutil
import subprocess
import sys
import tempfile

if len(sys.argv) != 3:
    sys.exit("usage: check_thorn.py SHEN_JIT_REPO YGGDRASIL_CLI")
repo, cli = (Path(arg).resolve() for arg in sys.argv[1:])
sys.path.insert(0, str(Path(__file__).resolve().parents[1] / "thorn"))
from fixtures import check_revision
check_revision(repo)
sys.path.insert(0, str(repo / "tests/bench"))
from thorn_compile import AUDIT, problem_cases, same_proof, thorn_ok

prover = repo / "build/shen-jit-thorn"
cases = problem_cases()
for name in ("schubert", "meaning", "set", "groups"):
    with tempfile.TemporaryDirectory() as tmp:
        work = Path(tmp)
        src = work / (name + ".shen")
        shutil.copyfile(repo / ".deps/kernel/lib/thorn/Problems" / src.name, src)
        subprocess.run([cli, "shake", src, "out"], cwd=work, timeout=120,
                       env=dict(os.environ, YGGDRASIL_HOST=str(prover)), check=True)
        original = work / "out" / (name + ".kl")
        rewritten = work / "rewritten.kl"
        subprocess.run([sys.executable, Path(__file__).resolve().with_name("thorn.py"),
                        original, rewritten], cwd=work, timeout=60, check=True)
        expected = [line for line in cases[name] if line != "finished"]
        count = sum(line.endswith(" inferences") for line in expected)
        proofs = []
        for program in (original, rewritten):
            cwd = work / program.stem
            cwd.mkdir()
            text = subprocess.check_output([prover, "eval", *AUDIT, "-l", program],
                                           cwd=cwd, timeout=120, text=True)
            if not thorn_ok(expected)(text):
                raise SystemExit(f"changed verdict or inference count for {program}")
            proofs.append([(cwd / f"proof-{i+1}").read_bytes() for i in range(count)])
        if not all(map(same_proof, *proofs)):
            raise SystemExit(f"changed proof for {name}")
        print(name, count, "queries verified")
