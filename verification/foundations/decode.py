"""Independent iterative decoder for canonical KL and manifest v4."""
from dataclasses import dataclass
import re


def require(test, why):
    if not test:
        raise ValueError(why)


@dataclass
class Node:
    kind: bytes
    start: int
    end: int
    value: bytes | list

    def line(self):
        row = b"NODE %s %d %d" % (self.kind, self.start, self.end)
        return row + b" " + self.value if self.kind == b"a" else row


TOKEN = re.compile(rb'\(|\)| |\n|"[\x0a\x10\x11\x20-\x21\x23-\x5b\x5d-\x7e]*"|[!#-\x27*-\x5b\x5d-~]+')
KL = b"\n\n"


def parse(data, sep=KL):
    require(0 < len(data) <= 400000 and sep in (KL, b"\n"), "file bound")
    roots, stack, preorder = [], [], []
    pos, state = 0, "root"
    while pos < len(data):
        token = TOKEN.match(data, pos)
        require(token, f"invalid token at {pos}")
        raw, end = token.group(), token.end()
        if raw == b")":
            require(stack and state in ("first", "after"), "unexpected close")
            stack.pop().end = end
            state = "after"
            if not stack:
                require(data.startswith(sep, end), "file separator")
                end += len(sep)
                state = "root"
        elif raw == b" ":
            require(state == "after", "unexpected space")
            state = "next"
        else:
            require(state != "after" and raw != b"\n", "missing separator")
            if raw == b"(":
                require(len(stack) < 512, "depth")
                item = Node(b"s", pos, -1, [])
            else:
                require(stack, "bare form")
                if raw.startswith(b'"'):
                    item = Node(b"q", pos, end, raw[1:-1])
                else:
                    require(len(raw) <= 256, "atom bound")
                    item = Node(b"a", pos, end, raw)
            (stack[-1].value if stack else roots).append(item)
            preorder.append(item)
            if item.kind == b"s":
                stack.append(item)
                state = "first"
            else:
                state = "after"
        pos = end
    require(state == "root", "truncated form")
    return roots, preorder


def encode(node):
    if node.kind == b"s":
        return b"(" + b" ".join(map(encode, node.value)) + b")"
    if node.kind == b"q":
        return b'"' + node.value + b'"'
    return node.value


def atom(node, kind=b"a"):
    require(node.kind == kind, "wrong token type")
    return node.value


def definitions(forms):
    rows = {}
    for form in forms:
        tag, name, args, body = form.value
        require(atom(tag) == b"defun" and args.kind == b"s", "definition")
        key = atom(name)
        params = list(map(atom, args.value))
        require(key not in rows and len(set(params)) == len(params), "duplicate")
        rows[key] = (len(params), body)
    return rows


def actions(body):
    while body.kind == b"s" and body.value and body.value[0].value == b"do":
        tag, first, body = body.value
        require(atom(tag) == b"do", "quoted do")
        yield first
    yield body


def operation(node):
    if node.kind == b"s":
        parts = node.value
        if all(x.kind == b"a" for x in parts):
            words = [x.value for x in parts]
            if len(words) in (2, 3) and re.fullmatch(rb"[a-z*][a-z.*-]*", words[1]):
                if len(words) == 2 and words[0] == b"value":
                    return b"read " + words[1]
                if (len(words) == 3 and words[0] == b"set" and
                        re.fullmatch(rb"0|[1-9][0-9]{0,8}", words[2])):
                    return b"write " + b" ".join(words[1:])
    return b"opaque"


def manifest(forms, text, users, functions):
    rows = [row.value for row in forms]
    expected = [b"yggdrasil-manifest", b"kernel-version", b"kernel", b"init"]
    expected += [b"user"] * len(users) + [b"fn"] * len(functions)
    expected += b"primitives primitives-optional globals needs-eval init-order computed-names pruned-init reaches cannot-reach shaken".split()
    require(all(rows) and [atom(r[0], b"q") for r in rows] == expected, "manifest schema")
    fixed = [b"4", b"43.9", b"kernel.kl", b"shen.initialise"] + users
    lines = []
    aliases = {b"yggdrasil-manifest": b"manifest-version", b"primitives": b"primitive",
               b"primitives-optional": b"primitive-optional", b"globals": b"global"}
    for i, (key, row) in enumerate(zip(expected, rows)):
        kind = b"q" if key in (b"kernel-version", b"kernel", b"user", b"computed-names") else b"a"
        vals = [atom(x, kind) for x in row[1:]]
        if i < len(fixed):
            require(vals == [fixed[i]], "wrong profile or file order")
        elif key == b"fn":
            name, arity = list(functions.items())[i-len(fixed)]
            require(vals == [name, str(arity).encode()], "wrong function")
            vals = [b" ".join(vals)]
        elif key in (b"primitives", b"primitives-optional", b"globals", b"reaches", b"cannot-reach"):
            require(len(set(vals)) == len(vals), "duplicate entry")
        else:
            require(len(vals) == 1, "scalar expected")
        for value in vals:
            require(value and b"\n" not in value, "invalid line")
            lines.append(aliases.get(key, key) + b"=" + value + b"\n")
    require(b"".join(lines) == text, "manifest disagreement")
