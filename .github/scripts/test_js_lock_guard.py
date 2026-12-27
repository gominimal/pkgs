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
            'bun install "--frozen-lockfile"',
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
            "if npm install; then :; fi",
            "! npm install",
            'bash -c "cd x && npm install"',
            'v="$(cd x && npm install)"',
            "echo 'see #755'; npm install",
            "/usr/bin/npm install",
            "npm -g install x",
            "npm --prefix d install",
            "pnpm --dir d install",
            "yarn --cwd d install",
            "yarn",
            "npm update",
            "pnpm up",
            "bun update",
            'npm "install"',
            'npm run build "$(npm install)"',
            "npm run build $(npm install)",
        ):
            self.assertEqual(len(cmds(line)), 1, line)

    def test_fetching_a_package_to_run_it_fails(self):
        for line in ("npx tsc", "npm exec tsc", "bunx tsc", "bun x tsc", "pnpm dlx tsc", "yarn dlx tsc"):
            self.assertEqual(cmds(line), [line], line)
        for line in ("npx --no-install tsc", "npm exec --no tsc", "bunx --no-install tsc", "pnpm exec tsc", "npx --version"):
            self.assertEqual(cmds(line), [], line)

    def test_a_flag_for_the_fetched_package_does_not_count(self):
        for line in (
            "npx --yes eslint --version",
            "npx --yes eslint --no-install",
            "bunx eslint --no-install",
            "bun x eslint --no-install",
            "npm exec eslint -- --no",
        ):
            self.assertEqual(cmds(line), [line], line)
        self.assertEqual(cmds("npm exec eslint --no"), [])

    def test_other_commands_pass(self):
        for line in (
            "npm run install",
            "npm --prefix d run build",
            "npm --prefix d ci",
            "yarn --version",
            "yarn build",
            "command -v npm install",
            "bun build --compile x.ts",
        ):
            self.assertEqual(cmds(line), [], line)

    def test_a_flag_on_another_command_does_not_count(self):
        self.assertEqual(cmds("bun install; echo --frozen-lockfile"), ["bun install"])

    def test_continuations_are_joined(self):
        self.assertEqual(cmds("bun install \\\n  --frozen-lockfile"), [])
        self.assertEqual(g.unlocked("true\nnpm install -g \\\n  x.tgz"), [(2, "npm install -g x.tgz")])

    def test_comments_and_messages_are_not_commands(self):
        self.assertEqual(cmds("# npm install"), [])
        self.assertEqual(cmds("npm ci # not npm install"), [])
        self.assertEqual(cmds('echo "missing from the npm install" >&2'), [])
        self.assertEqual(cmds('echo "Run (npm install) manually"'), [])
        self.assertEqual(cmds("echo 'first; npm install'"), [])
        self.assertEqual(cmds('echo "it is \\"done\\"; npm install"'), [])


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
