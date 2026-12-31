"""Bare-image study adapter derived from the supplied 43.9 study jit/direct.py.
Runs only repository fixtures, using a disposable prepared v0.24 builder.
"""
from run import generate, export, host
import sys
import shutil
from concurrent.futures import ThreadPoolExecutor
from hashlib import sha256
from itertools import product
import json
import os
from pathlib import Path
import subprocess

root = Path(__file__).resolve().parent
env = {key: value for key, value in os.environ.items() if not key.startswith('SHEN_JIT_')}

def digest(b):
    return sha256(b).hexdigest()

def forms(text):
    # Only split canonical user KLambda emitted in this study. Quoted double
    # quotes use Shen c#34; syntax. The JIT stage 0 reader parses the forms.
    depth, string = 0, False
    for i, ch in enumerate(text):
        if ch == '"':
            string = not string
        if string:
            continue
        if ch == '(':
            if not depth:
                start = i
            depth += 1
        elif ch == ')':
            depth -= 1
            if depth == 0:
                yield text[start:i+1]
        elif depth == 0 and not ch.isspace():
            raise ValueError('Expected top-level list')
    if depth != 0 or string:
        raise ValueError('Unbalanced input')

def run(spec):
    case, side, fixed = spec
    source = inputs / case / side
    work = output / ('fixed' if fixed else 'build') / case / side
    work.mkdir(parents=True, exist_ok=True)
    kernel = (source / 'kernel.kl').read_bytes()
    manifest = (source / 'yggdrasil.manifest.txt').read_text().splitlines()
    users = [f[5:] for f in manifest if f.startswith('user=')]
    defs, tops, hashes = [], [], {}
    for file in users:
        data = (source / file).read_bytes()
        hashes[file] = digest(data)
        for x in forms(data.decode()):
            (defs if x.startswith('(defun ') else tops).append(x)
    body = '()'
    for t in reversed(tops):
        body = f'(do {t} {body})'
    driver = """
(defun shen.x.features.initialise (F) ())
(defun shen.x.programmable-pattern-matching.initialise () ())
(defun shen.x.namespaces.initialise () ())
(defun shen-jit.initialise () (do (set *argv* ()) (do (set *hush* false) (set shen-jit.*entry* probe.run))))
(defun probe.run () BODY)
""".replace('BODY', body)
    add_eval = fixed or 'needs-eval=true' in manifest
    if add_eval:
        port = (src / 'generated/stage0/shen-jit.forms').read_text().splitlines()
        names = {'shen-jit.eval-kl', 'shen-jit.builder?', 'shen-jit.not-builder'}
        helpers = [f for f in port if f.startswith('(defun ') and f.split()[1] in names]
        if len(helpers) != 3:
            raise ValueError('Unexpected port helper set')
        driver += '\n'.join(helpers) + '\n' + (src / 'generated/port/lower.kl').read_text()
    (work / 'core.kl').write_bytes(kernel + ('\n' + '\n'.join(defs) + driver).encode())
    for f in (src / 'generated/stage0').glob('*.sbc'):
        (work / f.name).write_bytes(b'')

    def execute(command, step, stdin=b''):
        p = subprocess.run(command, cwd=src if step=='lower' else work, input=stdin,
                           capture_output=True, timeout=90, env=env)
        (work / (step+'.out')).write_bytes(p.stdout)
        (work / (step+'.err')).write_bytes(p.stderr)
        if step in ('lower', 'boot'):
            p.check_returncode()
        return {'exit':p.returncode, 'stdout':p.stdout.decode(), 'stderr':p.stderr.decode()}

    target = str(work) + '/'
    execute([jit, 'script', 'src/lowerer/stage0.shen', target, target, 'core'], 'lower')
    execute([runtime, '--stage1', work, work / 'probe.img'], 'boot')
    exe = work / 'app'
    exe.write_bytes(runtime.read_bytes() + (work / 'probe.img').read_bytes())
    exe.chmod(0o755)
    data = fixtures / f'{case}.stdin'
    stdin = data.read_bytes() if data.exists() else b''
    outputs = [execute([exe], 'run'+str(k), stdin) for k in range(2)]
    if outputs[0] != outputs[1]:
        raise ValueError(f'Instability on {case}/{side}')
    expected = fixtures / f'{case}.expected'
    match = (outputs[0]['stdout'].encode() == expected.read_bytes()) if expected.exists() else None
    return {'case':case, 'side':side, 'kernel_sha256':digest(kernel), 'user_sha256':hashes,
            'stdin_sha256':digest(stdin), 'eval_support':add_eval, 'two_runs_identical':True,
            'matches_expected_stdout':match, **outputs[0]}


if __name__ == "__main__":
    src = Path(sys.argv[1]).resolve()
    runtime = src / "build/runtime"
    jit = Path(host).resolve()
    fixtures = root.parents[1] / "tests"
    output = Path(sys.argv[2]).resolve()
    output.mkdir(parents=True)
    inputs = output / "inputs"
    strict = os.environ.get("YGGDRASIL_STRICT_CLI")
    if strict:
        for case in ("fib", "hello", "symbolic", "exports-only", "macro-only", "tables"):
            directory = fixtures if case in ("fib", "hello") else root
            bundle = output / "bundles" / case
            bundle.parent.mkdir(exist_ok=True)
            subprocess.run([strict, "shake", "--strict", directory / f"{case}.shen", bundle],
                           check=True, timeout=90)
            subprocess.run([strict, "verify", bundle], check=True, timeout=90)
            for side, subdir in (("full", "full"), ("slice", "reduced")):
                shutil.copytree(bundle / subdir, inputs / case / side)
    else:
        generate(inputs)
        for case in ["computed-call", "fib", "hello", "metaeval", "prolog", "read-data"]:
            for side in ["full", "slice"]:
                export(case, side == "full", inputs / case / side, "tests")
    cases = sorted(p.name for p in inputs.iterdir())
    for fixed in (False, True):
        with ThreadPoolExecutor(2) as pool:
            records = list(pool.map(run, product(cases, ["full", "slice"], [fixed])))
        path = output / ("fixed-results.json" if fixed else "results.json")
        path.write_text(json.dumps(records, indent=2) + "\n")
        for row in records:
            print(row["case"], row["side"], row["exit"], repr((row["stdout"] or row["stderr"])[:80]))
        if strict:
            for full, reduced in zip(records[::2], records[1::2]):
                if full["exit"] or full["matches_expected_stdout"] is False:
                    raise ValueError(f"Reference failure: {full}")
                for key in ("exit", "stdout", "stderr", "user_sha256", "stdin_sha256"):
                    if full[key] != reduced[key]:
                        raise ValueError(f"{full['case']}: mismatched {key}")
            continue
        expected = json.loads((root.parents[1] / "evidence/jit024" / path.name).read_text())
        def observations(rows):
            return [(r["case"], r["side"], r["exit"], r["stdout"], r["stderr"]) for r in rows]
        # Preserve the historical oracle. Corrected observers must now
        # reproduce their full reference including exit status and stderr.
        for full, reduced in zip(expected[::2], expected[1::2]):
            if full["case"] in ("exports-only", "macro-only", "tables", "computed-call"):
                for key in ("exit", "stdout", "stderr"):
                    reduced[key] = full[key]
        if observations(records) != observations(expected):
            raise ValueError(f"Review changed behavior in {path}")
        for full, reduced in zip(records[::2], records[1::2]):
            for field in ("user_sha256", "stdin_sha256"):
                if full[field] != reduced[field]:
                    raise ValueError(f"{full['case']}: mismatched {field}")
