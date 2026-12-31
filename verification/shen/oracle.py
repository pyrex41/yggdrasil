"""Differential test against simultaneous substitution on locally nameless terms."""
import itertools
import os
import re
import subprocess
import tempfile
from pathlib import Path


def db(term, scope=()):
    tag, *args = term
    if tag == 'var':
        return ('bound', scope.index(term)) if term in scope else term
    if tag == 'abs':
        name, ty, body = args
        return tag, ty, db(body, (('var', name, ty),) + scope)
    if tag == 'app':
        return tag, *(db(x, scope) for x in args)
    raise ValueError(term)


def substitute(t, env):
    # Environment terms start at empty scope, so have no dangling indices.
    if t[0] in ('var', 'bound'):
        return env.get(t, t)
    if t[0] == 'abs':
        return 'abs', t[1], substitute(t[2], env)
    return 'app', substitute(t[1], env), substitute(t[2], env)


def show(t):
    return t if isinstance(t, str) else '[' + ' '.join(map(show, t)) + ']'


def parse(tokens):
    x = next(tokens)
    if x != '[':
        return x
    xs = []
    while (item := parse(tokens)) != ']':
        xs.append(item)
    return tuple(xs)


def cases():
    for ty, other in [('ind', 'bool'), ('bool', 'ind')]:
        x = ('var', 'x', ty)
        key = ('var', 'x_p', ty)
        free = ('var', 'z', ty)
        for depth in range(1, 4):
            for names in itertools.product(('x', 'x_p', 'x_p_p'), repeat=depth):
                for body in (x, key, free, ('var', 'x', other),
                             ('app', ('abs', 'z', ty, x), key)):
                    for name in names:
                        body = ('abs', name, ty, body)
                    yield body, {key: x, free: key}
                    yield body, {free: x, key: ('app', ('abs', 'z', ty, free), x)}


with tempfile.TemporaryDirectory() as directory:
    path = Path(directory) / 'oracle.shen'
    tests = list(cases())
    path.write_text(''.join(
        f'(output "RESULT ~A~%" (yh.subst-term {show(env.items())} {show(t)}))\n'
        for t, env in tests))
    output = subprocess.check_output([os.environ['YGGDRASIL_HOST'], 'eval',
        '-l', 'verification/shen/kernel.shen', '-e', f'(load "{path}")'],
        timeout=90, text=True)
    rows = re.findall(r'^RESULT (.*)$', output, re.M)
    for (term, env), row in zip(tests, rows, strict=True):
        actual = db(parse(iter(re.findall(r'\[|\]|[^\s\[\]]+', row))))
        expected = substitute(db(term), {k: db(v) for k, v in env.items()})
        if actual != expected:
            raise ValueError((term, env, actual, expected))
    print(len(rows), 'substitutions agree')
