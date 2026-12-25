import tempfile
import unittest
from pathlib import Path

import js_lock_guard as g


def cmds(text):
    return [c for _, c in g.unlocked(text)]


class Unlocked(unittest.TestCase):
    def test_locked_installs_pass(self):
        for line in (
            "npm ci --omit=dev",
            "bun install --linker=hoisted --frozen-lockfile --ignore-scripts",
            "pnpm install --frozen-lockfile",
            "yarn install --immutable",
            '(cd "$lib" && bun install --production --frozen-lockfile)',
        ):
            self.assertEqual(cmds(line), [], line)

    def test_floating_installs_fail(self):
        for line in (
            "npm install",
            "npm i left-pad",
            "bun install --ignore-scripts",
            "pnpm install",
            "bun add x --frozen-lockfile",
            '(cd "$lib" && npm install)',
            "if true; then npm install; fi",
            'HOME="/tmp/a b" CI=1 npm install',
        ):
            self.assertEqual(len(cmds(line)), 1, line)

    def test_a_flag_on_another_command_does_not_count(self):
        self.assertEqual(cmds("bun install; echo --frozen-lockfile"), ["bun install"])

    def test_continuations_are_joined(self):
        self.assertEqual(cmds("bun install \\\n  --frozen-lockfile"), [])
        self.assertEqual(g.unlocked("true\nnpm install -g \\\n  x.tgz"), [(2, "npm install -g x.tgz")])

    def test_comments_and_messages_are_not_commands(self):
        self.assertEqual(cmds("# npm install"), [])
        self.assertEqual(cmds("npm ci # not npm install"), [])
        self.assertEqual(cmds('echo "missing from the npm install" >&2'), [])


class Check(unittest.TestCase):
    def run_check(self, script, allowed):
        with tempfile.TemporaryDirectory() as d:
            p = Path(d) / "packages" / "a"
            p.mkdir(parents=True)
            (p / "build.sh").write_text(script)
            return g.check(Path(d), allowed)

    def test_an_exception_covers_its_exact_command_only(self):
        allowed = {("a", "npm install"): "why"}
        self.assertEqual(self.run_check("npm install\n", allowed), (1, []))
        self.assertEqual(len(self.run_check("npm install x\n", allowed)[1]), 2)

    def test_a_stale_exception_fails(self):
        self.assertEqual(len(self.run_check("npm ci\n", {("a", "npm install"): "why"})[1]), 1)


if __name__ == "__main__":
    unittest.main()
