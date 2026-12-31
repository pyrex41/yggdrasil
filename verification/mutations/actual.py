"""Exercise exact structural bundles and distinguish admission from replay."""
import argparse
import json
import os
from pathlib import Path
import subprocess
import tempfile

ROOT = Path(__file__).resolve().parents[2]
APPS = {"fib": "tests/fib.shen", "symbolic": "experiments/observers/symbolic.shen"}


def run(work, audit=False, mutations=False):
    cli = work / "yg"
    subprocess.run(["go", "build", "-o", cli, "."], cwd=ROOT, check=True, timeout=120)

    def invoke(*args):
        result = subprocess.run([cli, *args], cwd=ROOT, capture_output=True, timeout=180)
        if result.returncode != 1:
            raise ValueError((args, result.returncode, result.stderr[-500:]))
        return result

    def verify(directory, status, reason="", hol=False):
        args = ["verify", "--certificate-version", "2", "--json"]
        if hol:
            args.append("--hol4")
        report = json.loads(invoke(*args, directory).stdout)
        if (report["status"] != status or reason not in report["reason"]
                or (status == "UNKNOWN" and report["structural"] != "STRUCTURAL")
                or (hol and report["hol4_deletion"] != "STRUCTURAL")):
            raise ValueError((directory, report))
        return report

    for name, source in APPS.items():
        bundle = work / name
        result = invoke("shake", "--strict", "--certificate-version", "2", source, bundle)
        if b"UNKNOWN (ordered edits STRUCTURAL" not in result.stderr:
            raise ValueError(result.stderr)
        report = verify(bundle, "UNKNOWN", hol=audit)
        print(name, report)

    if not mutations:
        return
    for name in APPS:
        bundle = work / name
        other = work / ("symbolic" if name == "fib" else "fib")
        cert = (bundle / "certificate").read_bytes()
        if len(cert) != 750:
            raise ValueError("wrong certificate length")
        for label, data in {
            "version": cert[:2] + b"\x03" + cert[3:],
            "forward-reference": cert[:5] + b"\x02" + cert[6:],
            "unsupported-rule": cert[:6] + b"\xff" + cert[7:],
            "missing-conclusion": cert[:8] + cert[11:],
            "forged-reference": cert[:10] + b"\x00" + cert[11:],
            "truncated": cert[:-1], "extended": cert + b"K",
            "swapped": (other / "certificate").read_bytes(),
            "bitmap-only": (bundle / "witness").read_bytes(),
        }.items():
            (bundle / "certificate").write_bytes(data)
            verify(bundle, "REFUSED", "native ordered replay failed")
            print(name, label, "native refusal")
        (bundle / "certificate").write_bytes(cert)
        for key, reason in [("profile", "wrong profile"), ("witness", "wrong profile"),
                            ("application", "unrecognized"), ("full", "unrecognized"),
                            ("middle", "native ordered"), ("reduced", "native ordered")]:
            path = bundle / key
            original = path.read_bytes()
            path.write_bytes(original.replace(b"Y954", b"Y955", 1)
                             if key in ("middle", "reduced") else original + b"X")
            verify(bundle, "REFUSED", reason)
            path.write_bytes(original)
        path = bundle / "application"
        original = path.read_bytes()
        for observer in [b"(empty? (value *macros*))", b"(length (value *macros*))",
                         b"(macroexpand ())", b"(hd (value *macros*))",
                         b'(value (intern (cn "*mac" "ros*")))',
                         b"(defun helper () (value *macros*))\n\n(helper)",
                         b'(trap-error (simple-error "x") (lambda E (value *macros*)))',
                         b'(trap-error (simple-error "x") (lambda E (shen.<bterm> ())))']:
            path.write_bytes(original + observer + b"\n\n")
            verify(bundle, "REFUSED", "unrecognized")
        path.write_bytes(b"x" * 400001)
        verify(bundle, "REFUSED", "length")
        path.unlink()
        path.symlink_to(other / "application")
        verify(bundle, "REFUSED", "type")
        path.unlink()
        os.link(bundle / "full", path)
        verify(bundle, "REFUSED", "aliased")
        path.unlink()
        verify(bundle, "REFUSED", "count")
        path.write_bytes(original)
        (bundle / "extra").touch()
        verify(bundle, "REFUSED", "count")
        (bundle / "extra").unlink()
        verify(bundle, "UNKNOWN")
        print(name, "admission and edited-byte controls passed")


if __name__ == "__main__":
    parser = argparse.ArgumentParser()
    parser.add_argument("--audit", action="store_true")
    parser.add_argument("--mutations", action="store_true")
    options = parser.parse_args()
    with tempfile.TemporaryDirectory() as directory:
        run(Path(directory), options.audit, options.mutations)
