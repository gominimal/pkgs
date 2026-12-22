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


class UnfrozenInstalls(unittest.TestCase):
    def tools(self, sh):
        return [t for _, t, _ in r.unfrozen_installs(sh)]

    def test_kilocode_cli_shape_floats(self):
        self.assertEqual(self.tools("bun install --ignore-scripts\n"), ["bun"])

    def test_frozen_installs_do_not(self):
        sh = (
            "bun install --frozen-lockfile --ignore-scripts\n"
            "pnpm install --frozen-lockfile\n"
            "yarn install --immutable\n"
            "npm ci --omit=dev\n"
        )
        self.assertEqual(self.tools(sh), [])

    def test_npm_install_floats_even_pinned_at_the_top(self):
        sh = 'npm install -g --prefix="$OUTPUT_DIR/usr/libexec/eslint" "eslint@$MINIMAL_ARG_VERSION"\n'
        self.assertEqual(self.tools(sh), ["npm"])

    def test_pnpm_without_freeze_floats(self):
        self.assertEqual(self.tools("pnpm install --ignore-scripts\n"), ["pnpm"])

    def test_a_flag_on_a_continuation_line_counts(self):
        sh = "bun install \\\n  --frozen-lockfile\n"
        self.assertEqual(self.tools(sh), [])
        # Negative control: the same continuation without the flag floats,
        # reported on the line the command starts on.
        found = r.unfrozen_installs("echo hi\nbun install \\\n  --ignore-scripts\n")
        self.assertEqual([(n, t) for n, t, _ in found], [(2, "bun")])

    def test_comments_are_ignored(self):
        sh = "# a bare `npm install` would float\n  # bun install here\n"
        self.assertEqual(self.tools(sh), [])

    def test_a_hash_in_a_string_does_not_end_the_line(self):
        self.assertEqual(self.tools('echo "#x"; bun install\n'), ["bun"])


if __name__ == "__main__":
    unittest.main()
