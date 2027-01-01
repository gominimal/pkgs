#!/usr/bin/env python3
"""Unit tests for llvm_runtime_guard.py. Run: python3 -m unittest test_llvm_runtime_guard"""

import io
import os
import sys
import tempfile
import unittest
from contextlib import redirect_stderr, redirect_stdout

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import llvm_runtime_guard as g  # noqa: E402

HEAD = """let { subsetOf, BuildSpec, .. } = import "minimal.ncl" in
let glibc = import "../glibc/build.ncl" in
let llvm = import "../llvm/build.ncl" in
let llvm-22 = import "../llvm-22/build.ncl" in
let llvm-runtime = import "../llvm-runtime/build.ncl" in
"""


def recipe(runtime: str, extra: str = "") -> str:
    return HEAD + f"""{{
  name = "x",
  build_deps = [llvm],
  runtime_deps = [
    {runtime}
  ],
{extra}
}} | BuildSpec
"""


VIOLATIONS = {
    "subset": recipe('glibc, subsetOf llvm ["libllvm"],'),
    "multi-line subset": recipe('subsetOf\n      llvm\n      ["clangd"],'),
    "whole": recipe("glibc,\n    llvm,"),
    "whole, last, no comma": recipe("glibc,\n    llvm"),
    "renamed binding": recipe("cl,").replace("let llvm = ", "let cl = "),
    "inline import": recipe('subsetOf (import "../llvm/build.ncl") ["libclang"],'),
    "arch match": recipe("glibc ] @ (if is_arm then [llvm] else []) @ [ glibc,"),
}

CLEAN = {
    "llvm-runtime subset": recipe('glibc, subsetOf llvm-runtime ["libllvm"],'),
    "versioned line": recipe('subsetOf llvm-22 ["libs"],'),
    "test_deps": recipe("glibc,", extra="  tests = { t = { test_deps = [llvm], cmds = [] } },"),
    "comment": recipe('glibc, # not `subsetOf llvm ["libllvm"]`, and not llvm'),
    "string": recipe("glibc,", extra='  cmd = "runtime_deps = [llvm]",'),
}


class Guard(unittest.TestCase):
    def run_main(self, packages, allowed=None):
        saved = g.ALLOWED
        g.ALLOWED = allowed or {}
        try:
            with tempfile.TemporaryDirectory() as root:
                for name, text in packages.items():
                    os.makedirs(os.path.join(root, "packages", name))
                    with open(os.path.join(root, "packages", name, "build.ncl"), "w", encoding="utf-8") as f:
                        f.write(text)
                out = io.StringIO()
                with redirect_stdout(out), redirect_stderr(out):
                    rc = g.main([root, "--min-fields", "1"])
                return rc, out.getvalue()
        finally:
            g.ALLOWED = saved

    def test_negative_control_every_violation_fails(self):
        for label, text in VIOLATIONS.items():
            with self.subTest(label):
                rc, out = self.run_main({"x": text})
                self.assertEqual(rc, 1, out)

    def test_clean_forms_pass(self):
        for label, text in CLEAN.items():
            with self.subTest(label):
                rc, out = self.run_main({"x": text})
                self.assertEqual(rc, 0, out)

    def test_allowed_package_passes(self):
        rc, out = self.run_main({"x": VIOLATIONS["whole"]}, allowed={"x": "runs clang"})
        self.assertEqual(rc, 0, out)

    def test_stale_allowlist_entry_fails(self):
        rc, out = self.run_main({"x": CLEAN["llvm-runtime subset"]}, allowed={"x": "runs clang"})
        self.assertEqual(rc, 1)
        self.assertIn("stale-allowlist", out)

    def test_no_packages_is_unverified(self):
        with tempfile.TemporaryDirectory() as root, redirect_stderr(io.StringIO()):
            self.assertEqual(g.main([root]), 2)

    def test_too_few_fields_is_unverified(self):
        with tempfile.TemporaryDirectory() as root, redirect_stderr(io.StringIO()):
            os.makedirs(os.path.join(root, "packages"))
            self.assertEqual(g.main([root]), 2)


if __name__ == "__main__":
    unittest.main()
