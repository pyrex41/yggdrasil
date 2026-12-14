"""Check the host before loading its test helpers."""
from pathlib import Path
import subprocess


def check_revision(repo):
    expected = Path(__file__).with_name("shen-jit.rev").read_text().strip()
    actual = subprocess.check_output(["git", "-C", repo, "rev-parse", "HEAD"],
                                     timeout=10, text=True).strip()
    if actual != expected:
        raise SystemExit(f"expected Shen/JIT {expected}, found {actual} in {repo}")
