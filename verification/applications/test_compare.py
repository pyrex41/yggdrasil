import json
from pathlib import Path
import tempfile
import unittest
from compare import ROOT, compare


class Records(unittest.TestCase):
    def test_disagreement(self):
        rows = json.loads((ROOT / "evidence/jit024/strict/results.json").read_bytes())
        with tempfile.TemporaryDirectory() as tmp:
            path = Path(tmp) / "cases"
            for bad in (rows[:-1], rows + rows[:1], [{**rows[0], "stdout": "changed"}] + rows[1:]):
                path.write_text(json.dumps(bad))
                with self.assertRaises(ValueError):
                    compare(path)
