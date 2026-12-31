import os
from pathlib import Path
import tempfile
import unittest
from unittest.mock import patch

from snapshot import capture, stage


class SnapshotTest(unittest.TestCase):
    def setUp(self):
        temp = tempfile.TemporaryDirectory()
        self.addCleanup(temp.cleanup)
        self.base = Path(temp.name)
        self.root = self.base / "bundle"
        self.root.mkdir()
        self.names = ("kernel.kl", "last.kl")
        for name in self.names:
            (self.root / name).write_bytes(name.encode())

    def test_replacement_at_open(self):
        original = os.open

        def replace(path, flags, **kw):
            if path == self.names[-1]:
                (self.root / path).unlink()
                (self.root / path).symlink_to("kernel.kl")
            return original(path, flags, **kw)

        with patch("snapshot.os.open", replace), self.assertRaises(OSError):
            capture(self.root, self.names)

    def test_replace_after_read_and_interrupt(self):
        view = capture(self.root, self.names)
        (self.root / self.names[-1]).write_bytes(b"changed")
        with self.assertRaises(InterruptedError), stage(view) as dest:
            self.assertEqual((dest / self.names[-1]).read_bytes(), b"last.kl")
            raise InterruptedError
        self.assertFalse(dest.exists())
        with stage(view) as retry:
            self.assertEqual(tuple(capture(retry, self.names).items()), tuple(view.items()))

    def test_aliases(self):
        for names in [("..",), ("../x",), ("x", "X"), ("x", "x"), self.names[:1]]:
            with self.assertRaises(ValueError):
                capture(self.root, names)
        alias = self.base / "link"
        alias.symlink_to(self.root)
        with self.assertRaises(OSError):
            capture(alias, self.names)
        os.link(self.root / self.names[0], self.base / "other")
        with self.assertRaises(ValueError):
            capture(self.root, self.names)
