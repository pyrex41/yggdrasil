"""Lexical inventory, including dormant closures. Paths are syntactic only."""
import argparse
from collections import deque
from hashlib import sha256
import json
from pathlib import Path
import sys

sys.path.insert(0, str(Path(__file__).resolve().parents[1] / "foundations"))
from decode import atom, definitions, encode, parse, require
from dispatch import SPECIAL


def walk(node, env, delayed=False):
    if node.kind != b"s" or not node.value:
        return
    op, *args = node.value
    name = op.value if op.kind == b"a" else None
    if name is None or name in env or name[:1].isupper():
        yield node, None, env.get(name, "computed expression" if name is None else "unbound"), delayed
        yield from walk(op, env, delayed)
    elif name == b"cond":
        for clause in args:
            require(clause.kind == b"s" and len(clause.value) == 2, "cond clause")
            for part in clause.value:
                yield from walk(part, env, delayed)
        return
    elif name in SPECIAL:
        require(len(args) == SPECIAL[name], "special arity")
        if name in (b"lambda", b"let"):
            if name == b"let":
                yield from walk(args[1], env, delayed)
            binding = "lambda parameter" if name == b"lambda" else encode(args[1]).decode()
            yield from walk(args[-1], {**env, atom(args[0]): binding}, delayed or name == b"lambda")
            return
        delayed |= name == b"freeze"
    else:
        yield node, name, None, delayed
    for arg in args:
        yield from walk(arg, env, delayed)


def inventory(kernel, application):
    graph = {b"<top>": []}
    sources = {b"<top>": application}
    for data, is_kernel in ((kernel, True), (application, False)):
        for form in parse(data)[0]:
            if is_kernel or (form.value and form.value[0].value == b"defun"):
                name, = definitions([form])
                require(name not in graph, "duplicate definition")
                names = [atom(x) for x in form.value[2].value]
                env = {x: i for i, x in enumerate(names)}
                sources[name] = data
                graph[name] = list(walk(form.value[3], env))
            else:
                graph[b"<top>"].extend(walk(form, {}))
    return graph, sources


def paths(graph, root):
    seen = {root: [root.decode()]}
    queue = deque([root])
    while queue:
        caller = queue.popleft()
        for _, target, _, _ in graph.get(caller, []):
            if target in graph and target not in seen:
                seen[target] = seen[caller] + [target.decode()]
                queue.append(target)
    return seen


def all_sites(kernel, application):
    graph, sources = inventory(kernel, application)
    roots = [paths(graph, k) for k in (b"<top>", b"shen.initialise")]
    incoming = {}
    for parent, calls in graph.items():
        for node, target, _, deferred in calls:
            if target in graph:
                incoming.setdefault(target, []).append((parent, node, deferred))
    result = []
    for caller, calls in graph.items():
        for node, target, origin, deferred in calls:
            if target is not None:
                continue
            hints = []
            if isinstance(origin, int):
                for parent, call, delay in incoming.get(caller, []):
                    args = call.value[1:]
                    hints.append(dict(caller=parent.decode(), offset=call.start, delayed=delay,
                                      argument=encode(args[origin]).decode() if origin < len(args) else None))
            result.append(dict(caller=caller.decode(), offset=node.start, end=node.end,
                               artifact=sha256(sources[caller]).hexdigest(),
                               expression=encode(node).decode(), operator="<computed>",
                               arity=len(node.value)-1, origin=origin, delayed=deferred,
                               incoming=hints, paths=[p[caller] for p in roots if caller in p],
                               status="UNKNOWN", targets=None))
    return result


def reachable_dynamic(kernel, application, root=b"<top>"):
    return [x for x in all_sites(kernel, application) if any(p[0] == root.decode() for p in x["paths"])]


def compare(full, reduced, application):
    old, new = (all_sites(data, application) for data in (full, reduced))
    remaining = new.copy()
    missing = []
    for site in old:
        partner = next((r for r in remaining if r["caller"] == site["caller"]
                        and r["expression"] == site["expression"]), None)
        if partner is None:
            missing.append(site)
        else:
            remaining.remove(partner)
    return dict(full=old, reduced=new, disappeared=missing, added=remaining, status="UNKNOWN")


if __name__ == "__main__":
    parser = argparse.ArgumentParser()
    parser.add_argument("kernel", type=Path)
    parser.add_argument("application", type=Path)
    parser.add_argument("--reduced", type=Path)
    args = parser.parse_args()
    full, app = args.kernel.read_bytes(), args.application.read_bytes()
    result = (compare(full, args.reduced.read_bytes(), app)
              if args.reduced else {"full": all_sites(full, app), "status": "UNKNOWN"})
    print(json.dumps(result, indent=2, sort_keys=True))
