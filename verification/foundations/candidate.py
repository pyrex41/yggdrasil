"""Experimental candidates. Only the initializer may differ among retained rows."""
from hashlib import sha256

from decode import KL, actions, atom, definitions, encode, parse, require
from dispatch import sites

INIT = b"shen.initialise"


def slices(kernel):
    forms = parse(kernel)[0]
    definitions(forms)
    return {atom(form.value[1]): kernel[form.start:form.end + len(KL)] for form in forms}


def compare_rows(full, candidate):
    before = slices(full)
    after = slices(candidate)
    require(INIT in after and INIT in before, "missing initializer")
    require(list(after) == [name for name in before if name in after], "row order")
    for name, row in after.items():
        require(name == INIT or before[name] == row, "altered retained definition")
    return [key for key in before if key not in after]


def restore(kernel, ordinary, application):
    original = slices(kernel)
    proposed = slices(ordinary)
    require(set(proposed) <= set(original) and INIT in proposed, "foreign definition")
    rows = definitions(parse(kernel)[0])
    init = definitions(parse(ordinary)[0])[INIT]
    require(init[0] == rows[INIT][0] == 0, "initializer arity")
    rows[INIT] = init
    live = set(proposed)
    pending = [rows[f][1] for f in live] + parse(application)[0]
    while pending:
        body = pending.pop()
        if body.kind == b"s" and body.value and body.value[0].value == b"defun":
            body = body.value[3]
        for _, target, arity in sites(body):
            if target in rows:
                require(rows[target][0] == arity, "partial or overapplied call")
                if target not in live:
                    live.add(target)
                    pending.append(rows[target][1])
    result = b"".join(proposed[INIT] if k == INIT else row
                      for k, row in original.items() if k in live)
    dropped = compare_rows(kernel, result)
    require(len(dropped) > 0 and b"shen.f-error" in live, "missing deletion or error path")
    return result, dict(full_bytes=len(kernel), ordinary_bytes=len(ordinary),
                        candidate_bytes=len(result), restored=len(live-set(proposed)),
                        kept=len(live), deleted=len(dropped),
                        boot_actions=len(list(actions(init[1]))),
                        sha256=sha256(result).hexdigest())


def audit_cut(full, candidate):
    # Independent pass over retained bodies, including handlers and closures.
    universe = definitions(parse(full)[0])
    rows = definitions(parse(candidate)[0])
    dropped = set(compare_rows(full, candidate))
    require(rows[INIT][0] == universe[INIT][0] == 0, "boot arity")
    dynamic = []
    for caller, (_, body) in rows.items():
        for offset, target, arity in sites(body):
            if target is None:
                dynamic.append([caller.decode(), offset, arity])
            else:
                require(target not in dropped, "live incoming call")
                if target in rows:
                    require(arity == rows[target][0], "retained call arity")
    # Exhibit a deleted cycle, without inferring semantic deadness from syntax.
    pair = (b"shen.<bterm>", b"shen.<bterms>")
    for caller, target in (pair, pair[::-1]):
        require(caller in dropped and any(t == target for _, t, _ in sites(universe[caller][1])),
                "missing recursive deletion")
    return sorted(dynamic)


def intermediate(full, candidate):
    # Apply the unproved boot edit FIRST. Only deletion from here is audited.
    boot = slices(candidate)[INIT]
    return b"".join(boot if k == INIT else row for k, row in slices(full).items())


def registrations(kernel):
    init = definitions(parse(kernel)[0])[INIT][1]
    return [atom(x.value[1].value[1]).decode() for x in actions(init)
            if x.value[0].value == b"shen.set-lambda-form-entry"]


def retain_metadata(full, ordinary):
    """Copy only the empty macro assignment and ordered lambda subset."""
    orig = list(actions(definitions(parse(full)[0])[INIT][1]))
    hinted = list(actions(definitions(parse(ordinary)[0])[INIT][1]))
    require(encode(orig[3]) == b"(set *macros* (cons (cons shen.macros (lambda X (shen.macros X))) ()))",
            "unexpected macro installation")
    require(encode(hinted[3]) == b"(set *macros* ())", "unsupported macro hint")
    tag = b"shen.set-lambda-form-entry"
    indices = [i for i, node in enumerate(orig) if node.value[0].value == tag]
    require(indices == list(range(46, 229)), "unexpected registration region")
    retained = [encode(node) for node in hinted if node.value[0].value == tag]
    keys = set(registrations(ordinary))
    require(retained == [encode(orig[i]) for i in indices
                         if atom(orig[i].value[1].value[1]).decode() in keys],
            "must keep every ordered occurrence of selected keys")
    allowed = set(retained)
    require(retained == [encode(orig[i]) for i in indices if encode(orig[i]) in allowed],
            "changed or reordered lambda registration")
    seq = [encode(hinted[3]) if i == 3 else encode(node) for i, node in enumerate(orig)
           if i not in indices or encode(node) in allowed]
    body = b"".join(b"(do " + node + b" " for node in seq[:-1]) + seq[-1] + b")" * (len(seq)-1)
    return ordinary.replace(slices(ordinary)[INIT], b"(defun shen.initialise () " + body + b")" + KL)
