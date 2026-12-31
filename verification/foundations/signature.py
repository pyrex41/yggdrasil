"""Untrusted boot intervention for pinned controls only. No acceptance path."""
from decode import KL, actions, atom, definitions, encode, parse, require

RESET = b"(set shen.*sigf* ())"
PROBE = b'(pr (if (cons? (value shen.*sigf*)) "present" "empty") (stoutput))' + KL


RETURN_PROBE = PROBE.replace(b"(value shen.*sigf*)", b"(shen.initialise)")


def installation(node):
    op, cell, update = atom(node, b"s")
    require(atom(op) == b"set" and atom(cell) == b"shen.*sigf*", "write target")
    call, key, closure, old = atom(update, b"s")
    require(atom(call) == b"shen.assoc->" and encode(old) == b"(value shen.*sigf*)", "installer")
    tag, binder, _ = atom(closure, b"s")
    require(atom(tag) == b"lambda" and atom(binder)[:1].isupper(), "delayed argument")
    require(not atom(key)[:1].isupper(), "variable key")
    return atom(key)


def intervention(kernel, rows):
    seq = list(actions(rows[b"shen.initialise"][1]))
    resets = [i for i, item in enumerate(seq) if encode(item) == RESET]
    require(len(resets) == 1, "single reset")
    index = resets[0]
    tail = seq[index+1:]
    keys = [installation(x) for x in tail]
    require(len(keys) == 167 and len(set(keys)) == len(keys), "signature inventory")
    # The reset replaces its enclosing do, including the entire suffix.
    start = seq[index].start - 4
    end = tail[-1].end + len(tail)
    require(kernel[start:start+4] == b"(do " and
            kernel[tail[-1].end:end] == b")" * len(tail), "spine")
    changed = kernel[:start] + RESET + kernel[end:]
    after = definitions(parse(changed)[0])
    require([encode(x) for x in actions(after[b"shen.initialise"][1])] ==
            [encode(x) for x in seq[:index+1]], "unexpected boot edit")
    readers = [k.decode() for k, (_, body) in rows.items()
               if b"shen.*sigf*" in encode(body) and k != b"shen.initialise"]
    print("experimental signature suffix", start, end, len(keys), "installations",
          len(changed), "remaining bytes", len(kernel)-len(changed), "removed",
          "literal mentions", readers)
    return changed
