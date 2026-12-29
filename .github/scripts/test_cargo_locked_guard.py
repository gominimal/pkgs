#!/usr/bin/env python3
"""Unit tests for cargo_locked_guard.py."""

import os
import pathlib
import sys
import tempfile
import unittest

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import cargo_locked_guard as g  # noqa: E402


def problems(scripts, allowed=None):
    with tempfile.TemporaryDirectory() as d:
        root = pathlib.Path(d) / "packages"
        for package, text in scripts.items():
            (root / package).mkdir(parents=True)
            (root / package / "build.sh").write_text(text)
        return g.check(root, allowed or {})


class Guard(unittest.TestCase):
    def test_locked_and_frozen_pass(self):
        got, seen = problems({
            "a": "cargo build --locked --release\n",
            "b": "LD_PRELOAD=/x.so cargo build --frozen --release\n",
            "c": "cargo +nightly install --path . --locked\n",
        })
        self.assertEqual((got, seen), ([], 3))

    def test_unlocked_fails_with_its_line(self):
        got, _ = problems({"a": "set -e\ncargo build --release\n"})
        self.assertEqual(len(got), 1)
        self.assertIn("packages/a/build.sh:2:", got[0])

    def test_every_command_on_a_line_is_read(self):
        got, seen = problems({"a": "cargo build --locked && cargo install --path .\n"})
        self.assertEqual((len(got), seen), (1, 2))

    def test_continued_line(self):
        self.assertEqual(problems({"a": "cargo build --release \\\n  --locked\n"})[0], [])
        self.assertEqual(len(problems({"a": "cargo build --release \\\n  -p x\n"})[0]), 1)

    def test_options_before_the_subcommand(self):
        self.assertEqual(len(problems({"a": "cargo --config net.offline=true build --release\n"})[0]), 1)
        self.assertEqual(problems({"a": "cargo --config net.offline=true build --locked\n"}), ([], 1))
        self.assertEqual(len(problems({"a": "cargo -q -Z unstable-options build\n"})[0]), 1)

    def test_another_commands_flag_does_not_count(self):
        for sep in ("&", "|", ";", "||"):
            text = f"cargo build --release {sep} cargo install --path . --locked\n"
            got, seen = problems({"a": text})
            self.assertEqual((len(got), seen), (1, 2), sep)

    def test_a_redirection_does_not_end_a_command(self):
        for redirect in ("2>&1", "&>log", ">&2"):
            self.assertEqual(problems({"a": f"cargo build {redirect} --locked\n"}), ([], 1), redirect)

    def test_a_comment_does_not_count(self):
        self.assertEqual(len(problems({"a": "cargo build --release # TODO: add --locked\n"})[0]), 1)
        self.assertEqual(problems({"a": "cp a#b c; cargo build --locked # cargo build\n"}), ([], 1))

    def test_an_operator_in_a_quoted_message_does_not_start_a_command(self):
        for q in ("'", '"'):
            self.assertEqual(problems({"a": f"echo {q}To build; cargo build --release{q}\n"}), ([], 0))
        self.assertEqual(len(problems({"a": "echo 'a;b'; cargo build\n"})[0]), 1)

    def test_a_flag_for_the_program_run_does_not_count(self):
        self.assertEqual(len(problems({"a": "cargo run -p x -- build --locked\n"})[0]), 1)

    def test_comments_messages_and_other_words_are_not_commands(self):
        got, seen = problems({
            "a": "# cargo build --release\necho 'run cargo build'\ncargo tree\n"
                 "cp target/cargo build\nmy-cargo build\n",
        })
        self.assertEqual((got, seen), ([], 0))

    def test_allowed_package_passes_and_a_stale_entry_fails(self):
        scripts = {"a": "cargo build\n", "b": "cargo build --locked\n"}
        a, b = ("a", "cargo build"), ("b", "cargo build")
        self.assertEqual(problems(scripts, {a: "why"})[0], [])
        got, _ = problems(scripts, {a: "why", b: "why"})
        self.assertEqual(len(got), 1)
        self.assertIn("b: no script runs `cargo build`", got[0])

    def test_an_exception_covers_its_command_only(self):
        got, _ = problems({"a": "cargo build\ncargo install x\n"}, {("a", "cargo build"): "why"})
        self.assertEqual(len(got), 1)
        self.assertIn("cargo install x", got[0])

    def test_commands_that_resolve_are_read(self):
        for sub in ("fetch", "test", "bench"):
            got, _ = problems({"a": f"cargo {sub}\ncargo build --frozen\n"})
            self.assertEqual(len(got), 1, sub)

    def test_a_flag_at_the_end_of_a_subshell_or_string_counts(self):
        for text in ("(cd x && cargo build --locked)", 'bash -c "cargo build --locked"', "cargo build --locked>log"):
            self.assertEqual(problems({"a": text + "\n"}), ([], 1), text)
        for text in ("(cd x && cargo fetch)", 'bash -c "cargo build"', "v=$(cargo build)"):
            self.assertEqual(len(problems({"a": text + "\n"})[0]), 1, text)

    def test_every_exception_has_a_reason(self):
        self.assertTrue(all(g.UNLOCKED_ALLOWED.values()))


if __name__ == "__main__":
    unittest.main()
