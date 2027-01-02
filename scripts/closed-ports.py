"""Compare closed slices with the full kernel on two ports, as executables.

  python3 scripts/closed-ports.py YGGDRASIL SHEN_GO_DIR SHEN_JIT_DIR NEW_OUTPUT_DIR

Every program the profile accepts in tests/ and tests/closed/ is exported
twice, as a closed slice and with the whole kernel. Each port builds both, and
each pair must agree on standard output and exit status. Stock Shen/JIT also
loads the source file itself, which catches what both exports get wrong. There
a failed match also prints the tracking prompt (docs/closed-profile.md), which is
removed before comparing.
More arguments name the source files to use instead. SHEN_GO_DIR is a
shen-go source tree. SHEN_JIT_DIR is a tree from .github/build-shen-jit.sh.
The Shen/JIT image recipe is the one in experiments/observers/standalone.py.
"""
from concurrent.futures import ThreadPoolExecutor
from pathlib import Path
import json
import os
import re
import subprocess
import sys
import time

repo = Path(__file__).resolve().parents[1]
ygg, shen_go, shen_jit, out = (Path(a).resolve() for a in sys.argv[1:5])
env = {k: v for k, v in os.environ.items() if not k.startswith("SHEN_JIT_")}


def sh(*cmd, cwd=None, **kw):
    p = subprocess.run([str(c) for c in cmd], cwd=cwd, env=env, capture_output=True, timeout=600, **kw)
    if p.returncode:
        raise RuntimeError(f"{cmd}\n{p.stdout.decode()}{p.stderr.decode()}")
    return p


def forms(text):
    depth, quoted = 0, False
    for i, ch in enumerate(text):
        if ch == '"':
            quoted = not quoted
        elif quoted:
            continue
        elif ch == "(":
            if depth == 0:
                start = i
            depth += 1
        elif ch == ")":
            depth -= 1
            if depth == 0:
                yield text[start:i + 1]


def user_file(slice_dir):
    lines = (slice_dir / "yggdrasil.manifest.txt").read_text().splitlines()
    user, = [x[5:] for x in lines if x.startswith("user=")]
    return slice_dir / user


def build_go(slice_dir, work):
    sh(out / "yggdrasil-build", "-shen-go", shen_go, slice_dir, work)
    sh("go", "build", "-ldflags", "-s -w", "-o", "app", ".", cwd=work)
    return work / "app"


def build_jit(slice_dir, work):
    work.mkdir(parents=True)
    defs, tops = [], []
    for form in forms(user_file(slice_dir).read_text()):
        (defs if form.startswith("(defun ") else tops).append(form)
    body = "()"
    for top in reversed(tops):
        body = f"(do {top} {body})"
    driver = f"""
(defun shen.x.features.initialise (F) ())
(defun shen.x.programmable-pattern-matching.initialise () ())
(defun shen.x.namespaces.initialise () ())
(defun shen-jit.initialise () (do (set *argv* ()) (do (set *hush* false) (set shen-jit.*entry* closed.run))))
(defun closed.run () {body})
"""
    kernel = (slice_dir / "kernel.kl").read_text()
    if "(defun do " not in kernel:
        raise RuntimeError("the slice has no do")
    if slice_dir.name == "full":  # the full kernel can evaluate
        port = (shen_jit / "generated/stage0/shen-jit.forms").read_text().splitlines()
        names = {"shen-jit.eval-kl", "shen-jit.builder?", "shen-jit.not-builder"}
        driver += "\n".join(f for f in port if f.startswith("(defun ") and f.split()[1] in names)
        driver += "\n" + (shen_jit / "generated/port/lower.kl").read_text()
    (work / "core.kl").write_text(kernel + "\n" + "\n".join(defs) + driver)
    for f in (shen_jit / "generated/stage0").glob("*.sbc"):
        (work / f.name).write_bytes(b"")
    target = str(work) + "/"
    sh(shen_jit / "build/shen-jit", "script", "src/lowerer/stage0.shen", target, target, "core", cwd=shen_jit)
    runtime = shen_jit / "build/runtime"
    sh(runtime, "--stage1", work, work / "app.img", cwd=work)
    app = work / "app"
    app.write_bytes(runtime.read_bytes() + (work / "app.img").read_bytes())
    app.chmod(0o755)
    return app


def observe(app, stdin):
    times = []
    for _ in range(5):
        start = time.perf_counter()
        p = subprocess.run([app], input=stdin, env=env, capture_output=True, timeout=60)
        times.append(time.perf_counter() - start)
    return {"exit": p.returncode, "stdout": p.stdout.decode("utf-8", "replace"),
            "stderr": p.stderr.decode("utf-8", "replace")[:300],
            "bytes": app.stat().st_size, "best_ms": round(min(times) * 1000, 1)}


def program(source):
    name = source.stem
    here = out / name
    p = subprocess.run([ygg, "shake", "--closed", source, here / "closed"], env=env, capture_output=True)
    if p.returncode:
        return None
    sh(ygg, "shake", source, here / "full", "--no-shake", "--host", "builtin")
    data = source.with_suffix(".stdin")
    stdin = data.read_bytes() if data.exists() else b""
    row = {"program": name, "kernel_bytes": (here / "closed/kernel.kl").stat().st_size}
    for port, build in (("go", build_go), ("jit", build_jit)):
        for side in ("closed", "full"):
            row[f"{port}-{side}"] = observe(build(here / side, here / f"{port}-{side}"), stdin)
    p = subprocess.run([shen_jit / "build/shen-jit", "script", source], input=stdin, env=env, capture_output=True, timeout=60)
    row["source"] = {"exit": p.returncode, "stdout": p.stdout.decode("utf-8", "replace"), "stderr": p.stderr.decode("utf-8", "replace")[:300]}
    return row


out.mkdir(parents=True)
sh("go", "build", "-o", out / "yggdrasil-build", "github.com/pyrex41/shen-go/cmd/yggdrasil-build", cwd=repo)
sources = [Path(a) for a in sys.argv[5:]] or sorted(repo.glob("tests/*.shen")) + sorted(repo.glob("tests/closed/accept-*.shen"))
with ThreadPoolExecutor(os.cpu_count()) as pool:
    rows = [r for r in pool.map(program, sources) if r]
(out / "results.json").write_text(json.dumps(rows, indent=2, ensure_ascii=False) + "\n")
bad = 0
for row in rows:
    for port in ("go", "jit"):
        a, b = row[f"{port}-closed"], row[f"{port}-full"]
        same = a["stdout"] == b["stdout"] and (a["exit"] == 0) == (b["exit"] == 0)
        bad += not same
        print(f"{row['program']:22} {port:4} {'same' if same else 'DIFFERENT'} exit {a['exit']}/{b['exit']}"
              f"  {a['bytes'] // 1000}/{b['bytes'] // 1000} KB  {a['best_ms']}/{b['best_ms']} ms")
    a, b = row["jit-closed"], row["source"]
    said = re.sub(r"partial function (\S+);\ntrack \1\?  \(y/n\) ", "", b["stdout"])
    same = (a["exit"] == 0) == (b["exit"] == 0) and a["stdout"] == said
    bad += not same
    print(f"{row['program']:22} load {'same' if same else 'DIFFERENT'} exit {a['exit']}/{b['exit']}")
if bad or not rows:
    sys.exit(f"{bad} differences in {len(rows)} programs")
