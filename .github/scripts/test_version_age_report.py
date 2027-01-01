#!/usr/bin/env python3
"""Unit tests for version_age_report.py. Run: python3 -m unittest test_version_age_report"""

import os
import sys
import unittest

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import version_age_report as v  # noqa: E402


class Resolve(unittest.TestCase):
    def test_null_attrs_read_as_no_attrs(self):
        self.assertEqual(v.resolve({"attrs": None}), v.resolve({}))
        # Control: attrs that are there are read.
        self.assertEqual(v.resolve({"attrs": {"upstream_version": {"value": "6.5-20250830"}}})[1], "2025-08-30")


if __name__ == "__main__":
    unittest.main()
