#!/usr/bin/env python3
"""Unit tests for network_decl_report.py. Run: python3 -m unittest test_network_decl_report"""

import os
import sys
import unittest

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import network_decl_report as r  # noqa: E402


class DeclaresInternet(unittest.TestCase):
    def test_the_fleet_shape(self):
        ncl = "  needs =\n    {\n      dns = {},\n      internet = {},\n    } | Needs,\n"
        self.assertTrue(r.declares_internet(ncl))

    def test_inline(self):
        self.assertTrue(r.declares_internet("needs = { dns = {}, internet = {} },"))

    def test_a_comment_is_not_a_declaration(self):
        self.assertFalse(r.declares_internet("# needs.internet, so this closure gets ca-certificates"))
        self.assertFalse(r.declares_internet("  # internet = {},"))

    def test_a_longer_name_is_not_internet(self):
        self.assertFalse(r.declares_internet("needed_for_internet = {},"))

    def test_dns_alone_is_not_internet(self):
        self.assertFalse(r.declares_internet("needs = { dns = {} },"))


if __name__ == "__main__":
    unittest.main()
