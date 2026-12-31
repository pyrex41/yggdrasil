"""Reconstruct the two inventories in a fresh directory before running tools."""
from hashlib import sha256
import os
from pathlib import Path
import shutil
import stat
import subprocess
import tempfile

HERE = Path(__file__).resolve().parent
ROOT = HERE.parents[1]
BASE = "3fd6cca0da46da0c34bf1f1267bfd0d325b657b2694cf42193ae9d50624162e6"


def reconstruct(dest):
    seen, identities = set(), set()
    for manifest in ("baseline.sha256", "extensions.sha256"):
        lines = (HERE / manifest).read_bytes()
        if manifest == "baseline.sha256" and sha256(lines).hexdigest() != BASE:
            raise ValueError("baseline inventory drift")
        for line in lines.decode().splitlines():
            digest, name = line.split("  ", 1)
            # The dump is archival. The portable handoff is pinned in extensions.
            if manifest == "baseline.sha256" and name in ("repomix-output.xml", "verification/HANDOFF.md"):
                continue
            relative = Path(name)
            if (relative.is_absolute() or ".." in relative.parts or name in seen
                    or relative.as_posix() != name):
                raise ValueError(name)
            source = ROOT / name
            if source.resolve() != source or not source.is_file():
                raise ValueError(name)
            with source.open("rb") as f:
                info = os.fstat(f.fileno())
                identity = info.st_dev, info.st_ino
                if identity in identities or not stat.S_ISREG(info.st_mode):
                    raise ValueError("aliased file " + name)
                data = f.read(32 * 1024 * 1024 + 1)
            if len(data) > 32 * 1024 * 1024 or sha256(data).hexdigest() != digest:
                raise ValueError("snapshot drift " + name)
            target = dest / name
            target.parent.mkdir(parents=True, exist_ok=True)
            target.write_bytes(data)
            target.chmod(0o700 if info.st_mode & 0o111 else 0o600)
            identities.add(identity)
            seen.add(name)
    print("Reconstructed", len(seen), "pinned files", flush=True)


def main():
    with tempfile.TemporaryDirectory() as directory:
        dest = Path(directory).resolve()
        reconstruct(dest)
        env = dict(os.environ, GOCACHE=str(dest / ".go-cache"), PYTHONDONTWRITEBYTECODE="1")
        for target in ("preservation-native", "preservation-audit", "preservation-mutations",
                       "preservation-applications", "preservation-paper", "research-check"):
            stage = env.copy()
            if target == "preservation-native":
                stage.pop("HOLMAKE", None)
                stage["PATH"] = os.pathsep.join(x for x in env["PATH"].split(os.pathsep)
                                                if not any(shutil.which(t, path=x) for t in ("Holmake", "anvil")))
            subprocess.run(["make", target], cwd=dest, env=stage, timeout=600, check=True)
        subprocess.run(["python3", "-B", "verification/foundations/clean.py"], cwd=dest,
                       env=env, timeout=1000, check=True)
        subprocess.run(["go", "test", "-count=1", "-timeout", "10m", "./..."],
                       cwd=dest, env=env, timeout=650, check=True)


if __name__ == "__main__":
    main()
