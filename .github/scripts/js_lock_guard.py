#!/usr/bin/env python3
"""JS lockfile guard: a recipe installs JavaScript dependencies only from a
lockfile (gominimal/pkgs#755).

Without one the dependency tree is resolved at build time: two builds of the
same recipe can ship different code, a compromised new release of any transitive
dependency lands with no diff to review, and the vulnerability scanner has no
list of what shipped. A lockfile pins every package by version and sha512.

Accepted:  `npm ci`; `bun install --frozen-lockfile`;
           `pnpm install --frozen-lockfile`; `yarn install --immutable` or
           `--frozen-lockfile`.
Rejected:  `npm install`, and any bun/pnpm/yarn install without its flag, or an
           `add`, unless the exact command is listed in ALLOWED with a reason.

An ALLOWED entry whose command is no longer in the recipe also fails, so the
list only shrinks. Reads packages/*/*.sh as text; a command counts only where the
shell would run one, so comments and messages do not match.

Exit codes: 0 = PASS, 1 = violations found, 2 = UNVERIFIED (no recipes found).
"""

from __future__ import annotations

import os
import re
import sys
from pathlib import Path

ALLOWED: dict[tuple[str, str], str] = {
    (
        "pi-coding-agent",
        'npm install -g --prefix="$OUTPUT_DIR/usr/libexec/pi" "pi-coding-agent-$MINIMAL_ARG_VERSION.tgz"',
    ): "the sha256-pinned tarball bundles npm-shrinkwrap.json, which npm install obeys",
    (
        "opencode-cli",
        "bun install --ignore-scripts",
    ): "#755: our bun rejects upstream's bun.lock; needs a lock made with our bun",
    (
        "kilocode-cli",
        "bun install --ignore-scripts",
    ): "#755: our bun rejects upstream's bun.lock; needs a lock made with our bun",
    (
        "next",
        'npm install -g --prefix="$OUTPUT_DIR/usr/libexec/next" "/tmp/next-$MINIMAL_ARG_VERSION.tgz"',
    ): "#755: next's runtime dependencies are not locked yet",
    (
        "next",
        'npm install --ignore-scripts "sharp@$SHARP_VERSION" node-addon-api@8.9.2 node-gyp@13.0.2',
    ): "#755: needs a lock for the sharp build, as letta-code has",
}

# Where the shell starts a command: the line, a separator or group, or a keyword,
# then any VAR=value prefixes.
COMMAND = re.compile(
    r"""(?:^|&&|\|\||[;|({]|\b(?:then|do|else|exec)\s)\s*
        (?:[A-Za-z_]\w*=(?:"[^"]*"|'[^']*'|\S)*\s+)*
        (?P<cmd>(?P<tool>npm|bun|pnpm|yarn)\s+(?P<sub>install|i|add)\b(?P<args>[^;&|)]*))""",
    re.VERBOSE,
)
LOCKED_FLAGS = {
    "npm": (),
    "bun": ("--frozen-lockfile",),
    "pnpm": ("--frozen-lockfile",),
    "yarn": ("--immutable", "--frozen-lockfile"),
}


def logical_lines(text: str) -> list[tuple[int, str]]:
    """(line number, line) with backslash continuations joined and comments dropped."""
    out: list[tuple[int, str]] = []
    start, buf = 0, ""
    for n, raw in enumerate(text.splitlines(), 1):
        if not buf:
            start = n
            if raw.lstrip().startswith("#"):
                continue
        line = re.sub(r"\s#.*$", "", raw)
        if line.endswith("\\"):
            buf += line[:-1] + " "
            continue
        out.append((start, buf + line))
        buf = ""
    if buf:
        out.append((start, buf))
    return out


def unlocked(text: str) -> list[tuple[int, str]]:
    """(line number, command) for each install that no lockfile governs."""
    found = []
    for n, line in logical_lines(text):
        for m in COMMAND.finditer(line):
            flags = m["args"].split()
            if m["sub"] != "add" and any(f in flags for f in LOCKED_FLAGS[m["tool"]]):
                continue
            found.append((n, " ".join(m["cmd"].split())))
    return found


def check(root: Path, allowed: dict[tuple[str, str], str]) -> tuple[int, list[str]]:
    """(scripts read, problems)."""
    scripts = sorted((root / "packages").glob("*/*.sh"))
    problems, used = [], set()
    for path in scripts:
        pkg = path.parent.name
        for n, cmd in unlocked(path.read_text(encoding="utf-8", errors="replace")):
            if (pkg, cmd) in allowed:
                used.add((pkg, cmd))
                continue
            problems.append(
                f"{path.relative_to(root)}:{n}: `{cmd}` resolves dependencies at build time; "
                "install from a lockfile (AGENTS.md, Node pattern)"
            )
    for pkg, cmd in sorted(set(allowed) - used):
        problems.append(f"packages/{pkg}: ALLOWED lists `{cmd}`, which is gone; delete the entry")
    return len(scripts), problems


def main() -> int:
    root = Path(sys.argv[1]) if len(sys.argv) > 1 else Path(".")
    count, problems = check(root, ALLOWED)
    if not count:
        print("UNVERIFIED: no packages/*/*.sh found", file=sys.stderr)
        return 2
    for p in problems:
        print(f"::error title=js-lock guard::{p}")
    verdict = f"{len(problems)} problem(s)" if problems else "PASS"
    text = f"## js-lock guard: {verdict} ({count} scripts, {len(ALLOWED)} listed exceptions)\n"
    print(text)
    if summary := os.environ.get("GITHUB_STEP_SUMMARY"):
        with open(summary, "a", encoding="utf-8") as f:
            f.write(text + "".join(f"- {p}\n" for p in problems))
    return 1 if problems else 0


if __name__ == "__main__":
    sys.exit(main())
