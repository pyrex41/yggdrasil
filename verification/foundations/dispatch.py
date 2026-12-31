"""Diagnostics on direct syntactic calls. Never a closed-world certificate."""
from collections import deque
from decode import atom, definitions, encode, parse, require

SPECIAL = {b"if": 3, b"and": 2, b"or": 2, b"do": 2, b"trap-error": 2,
           b"freeze": 1, b"lambda": 2, b"let": 3}


def sites(node, delayed=True):
    # Traverse both branches and every delayed body. A cond clause is a
    # test/result pair, never an application of the test to the result.
    pending = [node]
    while pending:
        term = pending.pop()
        if term.kind != b"s" or not term.value:
            continue
        op, *args = term.value
        if op.kind != b"a":
            yield term.start, None, len(args)
            pending.append(op)
        elif op.value == b"cond":
            for clause in args:
                pair = atom(clause, b"s")
                require(len(pair) == 2, "cond clause")
                pending.extend(pair)
            continue
        elif op.value in (b"lambda", b"freeze") and not delayed:
            continue
        elif op.value in SPECIAL:
            require(len(args) == SPECIAL[op.value], "special form arity")
        elif op.value[:1].isupper():
            yield term.start, None, len(args)
        else:
            yield term.start, op.value, len(args)
        pending.extend(args)


def inventory(kernel, application, delayed):
    rows = definitions(parse(kernel)[0])
    forms = parse(application)[0]
    top = []
    for form in forms:
        if form.value and form.value[0].value == b"defun":
            item = definitions([form])
            require(rows.keys().isdisjoint(item), "application collision")
            rows.update(item)
        else:
            top.append(form)
    graph = {f: list(sites(body, delayed)) for f, (_, body) in rows.items()}
    graph[b"<top>"] = [call for form in top for call in sites(form, delayed)]
    return rows, graph


def report(rows, graph, root):
    seen = set()
    paths = {root: [root.decode()]}
    work = deque([root])
    unresolved, dynamic, mismatch = set(), [], []
    while work:
        f = work.popleft()
        if f in seen:
            continue
        seen.add(f)
        for offset, target, arity in graph[f]:
            if target is None:
                dynamic.append((f.decode(), offset))
            elif target not in rows:
                unresolved.add((target.decode(), arity))
            elif rows[target][0] != arity:
                mismatch.append((f.decode(), offset, target.decode(), arity, rows[target][0]))
            else:
                paths.setdefault(target, paths[f] + [target.decode()])
                work.append(target)
    seen.discard(b"<top>")
    first = min((paths[f.encode()] for f, _ in dynamic), key=len, default=[])
    return dict(first_dynamic_path=first, root=root.decode(), definitions=len(seen), dynamic=sorted(dynamic),
                mismatched=sorted(mismatch), external=sorted(unresolved),
                sigf_mentions=sorted(k.decode() for k in seen if b"shen.*sigf*" in encode(rows[k][1])))


def reports(kernel, application):
    result = {}
    for delayed in (True, False):
        rows, graph = inventory(kernel, application, delayed)
        result["all_bodies" if delayed else "skip_delayed"] = [
            report(rows, graph, root) for root in (b"shen.initialise", b"<top>")]
    return result
