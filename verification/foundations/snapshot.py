"""Ordered, flat exports under a trusted private parent directory (POSIX)."""
import os
import re
import stat
import tempfile
from contextlib import contextmanager
from pathlib import Path
from types import MappingProxyType

from decode import require


def stamp(info):
    return (info.st_dev, info.st_ino, info.st_size, info.st_mtime_ns,
            info.st_ctime_ns, info.st_nlink, info.st_mode)


def capture(root, names):
    names = tuple(names)
    require(0 < len(names) <= 64 and len(set(names)) == len(names), "inventory")
    require(all(re.fullmatch(r"[A-Za-z0-9][A-Za-z0-9_.-]{0,127}", n) for n in names),
            "flat names only")
    require(len({n.lower() for n in names}) == len(names), "case alias")
    fd = os.open(root, os.O_RDONLY | os.O_DIRECTORY | os.O_NOFOLLOW)
    try:
        start = stamp(os.fstat(fd))
        with os.scandir(fd) as entries:
            found = set()
            for item in entries:
                require(item.name in names, "unexpected file")
                found.add(item.name)
        require(found == set(names), "missing file")
        data, stamps = {}, {}
        for name in names:
            before = os.stat(name, dir_fd=fd, follow_symlinks=False)
            require(stat.S_ISREG(before.st_mode) and before.st_nlink == 1, "not a private file")
            require(0 < before.st_size <= 400000, "size")
            stamps[name] = stamp(before)
            handle = os.open(name, os.O_RDONLY | os.O_NONBLOCK | os.O_NOFOLLOW, dir_fd=fd)
            with os.fdopen(handle, "rb") as stream:
                require(stamp(os.fstat(handle)) == stamps[name], "changed before read")
                raw = stream.read(400001)
                require(len(raw) == before.st_size and stamp(os.fstat(handle)) == stamps[name],
                        "changed during read")
                data[name] = raw
        for name in names:
            require(stamp(os.stat(name, dir_fd=fd, follow_symlinks=False)) == stamps[name],
                    "changed after read")
        require(start == stamp(os.fstat(fd)) == stamp(os.stat(root, follow_symlinks=False)),
                "directory replaced")
        return MappingProxyType(data)
    finally:
        os.close(fd)


@contextmanager
def stage(snapshot, case="example"):
    # Only a complete, byte-identical private copy is exposed to the consumer.
    with tempfile.TemporaryDirectory() as tmp:
        require(re.fullmatch("[a-z]+", case), "invalid case")
        target = Path(tmp) / case / "full"
        target.mkdir(mode=0o700, parents=True)
        for name, raw in snapshot.items():
            require(re.fullmatch(r"[A-Za-z0-9][A-Za-z0-9_.-]{0,127}", name), "unsafe name")
            with (target / name).open("xb") as out:
                out.write(raw)
        restored = capture(target, snapshot)
        require(tuple(restored.items()) == tuple(snapshot.items()), "handoff")
        yield target
