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
Rejected:  `npm install`, any bun/pnpm/yarn install without its flag, an `add` or
           an `update`, and commands that fetch a package to run it (`npx`,
           `npm exec`, `bunx`, `bun x`, `pnpm dlx`, `yarn dlx`) unless told not
           to install. So is any subcommand not listed in SAFE.

Reads packages/*/*.sh as text. A tool's name counts wherever it stands as a word
outside comments and quoted messages, so a wrapper (`timeout 600 npm install`)
hides nothing. ALLOWED takes the exceptions: the exact command, how many times the
package runs it, and why. A count that is too high fails too, so the list only
shrinks.

Exit codes: 0 = PASS, 1 = violations found, 2 = UNVERIFIED (no recipes found).
"""

from __future__ import annotations

import os
import re
import sys
from collections import Counter
from pathlib import Path

ALLOWED: dict[tuple[str, str], tuple[int, str]] = {
    ("opencode-cli", "bun install --ignore-scripts"): (
        1,
        "#755: our bun rejects upstream's bun.lock; needs a lock made with our bun",
    ),
    ("kilocode-cli", "bun install --ignore-scripts"): (
        2,
        "#755: the models.dev tree's install does not use its bun.lock yet; our bun rejects kilocode's bun.lock",
    ),
    ("next", 'npm install -g --prefix="$OUTPUT_DIR/usr/libexec/next" "/tmp/next-$MINIMAL_ARG_VERSION.tgz"'): (
        1,
        "#755: next's runtime dependencies are not locked yet",
    ),
    ("next", 'npm install --ignore-scripts "sharp@$SHARP_VERSION" node-addon-api@8.9.2 node-gyp@13.0.2'): (
        1,
        "#755: needs a lock for the sharp build, as letta-code has",
    ),
}

# A tool's name as a word, with its arguments. Matched against a line whose quoted
# text is masked.
COMMAND = re.compile(
    r"""(?:^|(?<=[\s;&|(){}!`"']))
        (?P<cmd>(?:[^\s;&|(){}"']*/)?(?P<tool>npm|npx|bun|bunx|pnpm|pnpx|pnx|yarn|yarnpkg)(?=[\s;&|)}`"']|$)
        (?P<args>(?:\$\([^()]*\)|[^;&|)`])*))""",
    re.VERBOSE,
)
# Where a tool's name is not run: a `for` list, and asking where the tool is. The
# word that says so must itself be the command: `find . -type f -execdir npm install` is not.
NOT_RUN = re.compile(
    r"\bfor\s+\w+\s+in\s[^;]*$"
    r"|(?:^|[;&|(){}!`]|\b(?:if|then|else|elif|while|until|do)\s)\s*"
    r"(?:command\s+-[vV]|which|type|hash)\s[^;&|]*$"
)
# Subcommands that install nothing, or only what is already locked or installed.
# Anything else is reported.
SAFE = {
    "npm": {"ci", "run", "run-script", "test", "pack", "pkg", "config", "rebuild", "prune"},
    "bun": {"run", "build", "test", "pm"},
    "pnpm": {"run", "exec", "test", "build", "pack", "config", "rebuild", "prune"},
    "yarn": {"run", "test", "build", "pack", "config"},
}
INSTALL = {"install", "i"}
LOCKED_FLAGS = {
    "npm": (),
    "bun": ("--frozen-lockfile",),
    "pnpm": ("--frozen-lockfile",),
    "yarn": ("--immutable", "--frozen-lockfile"),
}
# Fetch-and-run commands, and the flags that keep them to what is installed. A flag
# after the package name (after `--` for npm) goes to that package, so it does not count.
RUN = {("npm", "exec"), ("npm", "x"), ("npx", ""), ("bun", "x"), ("bunx", "")}
FETCH = RUN | {("pnpm", "dlx"), ("yarn", "dlx"), ("pnpx", ""), ("pnx", "")}
NO_FETCH = ("--no", "--no-install")
INFO = ("--version", "-v", "--help", "-h")
SCRIPT_FILE = re.compile(r"\.[cm]?[jt]sx?$")
# Quoted text that is itself a script.
SCRIPT_ARG = re.compile(r"(?:\b(?:ba|da)?sh\s+(?:-\w+\s+)*-\w*c|\beval)\s+$")


def scan(line: str) -> tuple[str, str]:
    """(line without its comment, the same with quoted text masked).

    Masking replaces what could start a command (blanks, separators, #) inside
    quotes, position by position. The argument of `sh -c` or `eval`, and a
    `$(...)` or backticks in double quotes, are run by a shell, so they stay. A line with an
    unclosed quote is returned unmasked: that can only report too much.
    """
    out: list[str] = []
    quote, script, ticks, depth, i = "", False, False, 0, 0
    escaped = -1  # the position after an escaped character: not the start of a word
    while i < len(line):
        c = line[i]
        if c == "\\" and quote != "'" and i + 1 < len(line):
            out.append(c + ("_" if line[i + 1] in " \t;&|(){}#!`'\"" else line[i + 1]))
            i += 2
            escaped = i
            continue
        if not quote:
            if c == "#" and i != escaped and (i == 0 or line[i - 1] in " \t;&|()"):
                return line[:i].rstrip(), "".join(out).rstrip()
            if c in "'\"":
                quote = c
                script = bool(SCRIPT_ARG.search("".join(out)))
                out.append(";" if script else c)
            else:
                out.append(c)
        elif c == quote and not depth and not ticks:
            out.append(";" if script else c)
            quote, script = "", False
        elif script:
            out.append(c)
        elif quote == '"' and not depth and (ticks or c == "`"):
            ticks ^= c == "`"
            out.append(c)
        elif quote == '"' and (depth or line.startswith("$(", i)):
            depth += (c == "(") - (c == ")")
            if c == "$" and not depth:
                out.append("$(")
                depth, i = 1, i + 2
                continue
            out.append(c)
        else:
            out.append("_" if c in " \t;&|(){}#!`" else c)
        i += 1
    return (line, line) if quote else (line, "".join(out))


def logical_lines(text: str) -> list[tuple[int, str]]:
    """(line number, line) with backslash continuations joined and comments dropped."""
    out: list[tuple[int, str]] = []
    start, buf = 0, ""
    for n, raw in enumerate(text.splitlines(), 1):
        if not buf:
            start = n
        line = scan(buf + raw)[0]
        if line.endswith("\\") and raw.endswith("\\"):
            buf = line[:-1]
            continue
        out.append((start, line))
        buf = ""
    if buf:
        out.append((start, buf))
    return out


def subcommand(tool: str, args: list[str]) -> str:
    """The subcommand, or "" for none."""
    if (tool, "") in FETCH:
        return ""
    known = SAFE[tool] | INSTALL
    words = [i for i, a in enumerate(args) if not a.startswith("-")]
    # The word after an option may be its value (`npm --prefix d install`).
    while len(words) > 1 and words[0] > 0 and args[words[0] - 1].startswith("-") and args[words[0]] not in known:
        words = words[1:]
    # Bare yarn installs, so its only word may be an option's value (`yarn --cwd d`).
    if tool == "yarn" and len(words) == 1 and words[0] > 0 and args[words[0]] not in known:
        return ""
    return args[words[0]] if words else ""


def advice(tool: str, args: list[str]) -> str:
    """What to do about a command that can pick a package version at build time, or ""."""
    tool = {"yarnpkg": "yarn"}.get(tool, tool)
    args = [a for a in args if a not in ("]", "]]")]
    if tool == "bun" and args and args[0] in ("-e", "--eval", "-p", "--print"):
        return ""
    sub = subcommand(tool, args)
    if (tool, sub) in FETCH:
        own = args[args.index(sub) + 1 :] if sub else args
        ends = (i for i, a in enumerate(own) if a == "--" or (tool != "npm" and not a.startswith("-")))
        own = own[: next(ends, len(own))]
        if not sub and (not args or any(a in INFO for a in own)):
            return ""
        if (tool, sub) in RUN:
            if any(a in NO_FETCH for a in own):
                return ""
            flag = "--no" if tool == "npm" else "--no-install"
            return f"it can download the package it runs. Add the package to the lockfile, then pass {flag}"
        return f"it downloads the package it runs. Add the package to the lockfile, then use `{'yarn' if tool == 'yarn' else 'pnpm'} exec`"
    if sub in INSTALL or (tool == "yarn" and not sub):
        if any(a in LOCKED_FLAGS[tool] for a in args) or (not sub and any(a in INFO for a in args)):
            return ""
        use = f"Add {LOCKED_FLAGS[tool][0]}" if LOCKED_FLAGS[tool] else "Use `npm ci`"
        return f"it picks dependency versions at build time. {use}, with a committed or upstream lockfile"
    # A path is a script to run, or the tool's own file being copied.
    if not sub or sub in SAFE[tool] or "/" in sub or (tool == "bun" and SCRIPT_FILE.search(sub)):
        return ""
    return (
        f"`{tool} {sub}` is not known to keep to the lockfile. If it changes dependencies, remove it and "
        "commit the changed lockfile; if it installs nothing, add it to SAFE in js_lock_guard.py"
    )


def unlocked(text: str) -> list[tuple[int, str, str]]:
    """(line number, command, advice) for each command that no lockfile governs."""
    found = []
    for n, line in logical_lines(text):
        masked = scan(line)[1]
        pos = 0
        while m := COMMAND.search(masked, pos):
            # The arguments can hold a command of their own: `npm run x "$(npm install)"`.
            pos = m.start("args")
            if NOT_RUN.search(masked[: m.start("cmd")]):
                continue
            # With no arguments, yarn installs; a path to it can also be a directory.
            if not m["args"].strip("\"' ") and "/" in m["cmd"] and "bin/" not in m["cmd"]:
                continue
            args = re.sub(r"\$\([^()]*\)|[\"']", "", m["args"])
            if why := advice(m["tool"], args.split()):
                found.append((n, " ".join(line[m.start("cmd") : m.end("cmd")].split()), why))
    return found


def check(root: Path, allowed: dict[tuple[str, str], tuple[int, str]]) -> tuple[int, list[str]]:
    """(scripts read, problems)."""
    scripts = sorted((root / "packages").glob("*/*.sh"))
    problems, used = [], Counter()
    for path in scripts:
        pkg = path.parent.name
        for n, cmd, why in unlocked(path.read_text(encoding="utf-8", errors="replace")):
            used[pkg, cmd] += 1
            if used[pkg, cmd] > allowed.get((pkg, cmd), (0, ""))[0]:
                problems.append(f"{path.relative_to(root)}:{n}: `{cmd}`: {why} (AGENTS.md, Node pattern).")
    for (pkg, cmd), (count, _) in sorted(allowed.items()):
        if used[pkg, cmd] < count:
            problems.append(
                f"packages/{pkg}: ALLOWED lists `{cmd}` {count} time(s) and the scripts run it "
                f"{used[pkg, cmd]} time(s). Lower the count in .github/scripts/js_lock_guard.py, or delete the entry at 0."
            )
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
