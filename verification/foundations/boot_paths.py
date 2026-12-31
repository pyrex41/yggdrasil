"""Counterfactual direct-call inventory. Records premises, never admits a bundle."""
from collections import Counter
from hashlib import sha256

from decode import actions, atom, encode, require
from dispatch import inventory, sites

INIT = b"shen.initialise"
# Each exclusion needs semantic evidence. A missing site or new incoming
# edge to the callback invalidates this particular diagnostic.
EXCLUSIONS = {
    b"shen.arg->str": b"shen.vector->str",
    b"shen.set-lambda-form-entry": b"shen.f-error",
    b"shen.assoc-set": b"shen.f-error",
    b"shen.map-h": b"shen.f-error",
    b"shen.prodbutzero": b"shen.f-error",
}


def table_keys(seq):
    op, rest = atom(seq[43], b"s")
    require(atom(op) == b"shen.initialise-arity-table", "arity installation")
    keys = []
    while rest.value:
        cons, key, tail = atom(rest, b"s")
        cons2, number, rest = atom(tail, b"s")
        require(atom(cons) == atom(cons2) == b"cons", "arity pair")
        require(atom(number).isdigit(), "nonliteral arity")
        keys.append(atom(key))
    require(encode(rest) == b"()", "improper table")
    return keys


def conditional(kernel, application):
    rows, graph = inventory(kernel, application, True)
    seq = list(actions(rows[INIT][1]))
    keys = table_keys(seq)
    reg = []
    for action in seq:
        if action.value[0].value == b"shen.set-lambda-form-entry":
            _, pair = action.value
            cons, key, closure = atom(pair, b"s")
            require(atom(cons) == b"cons" and atom(closure, b"s")[0].value == b"lambda",
                    "registration shape")
            reg.append(atom(key))
    repeated = sorted(k.decode() for k, count in Counter(reg).items() if count > 1)
    # Compare static call multisets before and after deferring lambda bodies
    # only in the initializer. Handler bodies elsewhere remain in the graph.
    init_calls = graph[INIT]
    graph[INIT] = list(sites(rows[INIT][1], False))
    pending = [rows[INIT][1]]
    while pending:
        node = pending.pop()
        if node.kind == b"s" and node.value:
            op = node.value[0].value
            require(op not in (b"freeze", b"trap-error"), "unexpected eager handler or freeze")
            if op != b"lambda":
                pending.extend(node.value)
    source = {}
    for caller, excluded in EXCLUSIONS.items():
        source[caller.decode()] = sha256(encode(rows[caller][1])).hexdigest()
        edges = graph[caller]
        require(sum(target == excluded for _, target, _ in edges) == 1, "guard drift")
        graph[caller] = [edge for edge in edges if edge[1] != excluded]

    # The only incoming path to map must carry this particular closure.
    require(encode(rows[b"shen.hashkey"][1]) ==
            b"(let W4011 (map (lambda Z4012 (string->n Z4012)) (explode V4010)) (shen.prodbutzero W4011 1))",
            "callback drift")
    loop = graph[b"shen.map-h"]
    require([arity for _, name, arity in loop if name is None] == [1], "callback count")
    graph[b"shen.map-h"] = [(i, b"string->n" if target is None else target, n)
                            for i, target, n in loop]
    seen, pending, external = set(), [INIT], {}
    incoming = {key: set() for key in (b"map", b"shen.map-h", b"shen.set-lambda-form-entry")}
    while pending:
        caller = pending.pop()
        if caller in seen:
            continue
        seen.add(caller)
        for _, target, arity in graph[caller]:
            require(target is not None, "new dynamic site")
            if target in incoming:
                incoming[target].add(caller)
            if target in rows:
                require(rows[target][0] == arity, "call arity")
                pending.append(target)
            else:
                require(external.setdefault(target.decode(), arity) == arity, "external arity")
    require(incoming == {b"map": {b"shen.hashkey"}, b"shen.map-h": {b"map", b"shen.map-h"},
                         b"shen.set-lambda-form-entry": {INIT}}, "unaccounted callback caller")
    require(set(EXCLUSIONS) <= seen, "guarded path no longer reachable")
    return dict(definitions=sorted(f.decode() for f in seen), external=external,
                guarded_body_sha256=source, registrations=len(reg), repeated=repeated, arity_pairs=len(keys),
                deferred_sites=len(init_calls)-len(graph[INIT]))
