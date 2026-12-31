import sys
import unittest
from pathlib import Path

sys.path.insert(0, str(Path(__file__).parent))
from analyze import compare, reachable_dynamic


class DispatchTests(unittest.TestCase):
    def test_computed_operator_is_reported_with_span(self):
        kernel = b"(defun f (X) (X 1))\n\n(defun shen.initialise () ())\n\n"
        app = b"(f (lambda Y Y))\n\n"
        sites = reachable_dynamic(kernel, app)
        self.assertEqual(len(sites), 1)
        self.assertEqual(sites[0]["caller"], "f")
        self.assertEqual(sites[0]["operator"], "<computed>")

    def test_reduced_callers_are_explicitly_disappeared(self):
        full = b"(defun f (X) (X 1))\n\n(defun shen.initialise () ())\n\n"
        reduced = b"(defun shen.initialise () ())\n\n"
        app = b"(f (lambda Y Y))\n\n"
        report = compare(full, reduced, app)
        self.assertTrue(report["disappeared"])
        self.assertEqual(report["status"], "UNKNOWN")
