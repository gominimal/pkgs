#!/usr/bin/env python3
"""cargo-locked guard: every cargo build uses the lock file it was given.

Without `--locked` (or `--frozen`), cargo quietly re-resolves when Cargo.lock
is missing or doesn't match Cargo.toml, so two builds of one recipe can compile
different crates, and the crates that ship are not the ones the audit read.

A `cargo build`, `run`, `install`, `rustc`, `cbuild` or `cinstall` in a
packages/**/*.sh must pass `--locked` or `--frozen` before any `--`. A package
that can't goes in UNLOCKED_ALLOWED with the reason. An entry that no longer has
an unlocked command fails too, so the list can't go stale.

Not covered: cargo started through a variable (`"$CARGO" build`), from another
program (make, a Python build backend), or from build.ncl.

Exit codes: 0 = PASS, 1 = violations found, 2 = UNVERIFIED (no scripts found).
"""

from __future__ import annotations

import argparse
import pathlib
import re
import sys

UNLOCKED_ALLOWED: dict[str, str] = {
    "imgcatr": "upstream ships no Cargo.lock",
    "ut": "upstream's Cargo.lock doesn't match its Cargo.toml",
    "rust-arm-embedded": "builds a crate written by build.sh, with no dependencies, to get core and alloc",
    "verus-latest": "builds offline from its pinned, vendored crates",
    "charon": "builds offline from its pinned, vendored crates",
    "kani": "builds offline from its pinned, vendored crates",
    "kani-latest": "builds offline from its pinned, vendored crates",
}

# Options before the subcommand; the first group's take a separate value.
CARGO = re.compile(
    r"(?<![\w./$-])cargo(?:\s+\+\S+)?(?:\s+(?:--config|--color|-C|-Z)\s+\S+|\s+-\S+)*"
    r"\s+(?:build|run|install|rustc|cbuild|cinstall)(?=\s|$)"
)
LOCKED = re.compile(r"(?:^|\s)--(?:locked|frozen)(?=\s|$)")


def split_commands(line: str) -> list[str]:
    """A line's commands: cut at unquoted ; & | and at a trailing comment."""
    parts = [""]
    quote = None
    prev = " "
    i = 0
    while i < len(line):
        c = line[i]
        if c == "\\" and quote != "'":
            parts[-1] += line[i:i + 2]
            prev = "\\"
            i += 2
            continue
        if quote:
            if c == quote:
                quote = None
        elif c in "'\"":
            quote = c
        elif c == "#" and prev.isspace():
            break
        elif c in ";|" or (c == "&" and prev not in "<>" and line[i + 1:i + 2] != ">"):
            parts.append("")
            prev = " "
            i += 1
            continue
        parts[-1] += c
        prev = c
        i += 1
    return parts


def commands(text: str) -> list[tuple[int, str]]:
    """Each cargo build command in a shell script, with its first line number."""
    out = []
    lines = text.splitlines()
    i = 0
    while i < len(lines):
        start = i
        line = lines[i]
        i += 1
        if line.lstrip().startswith("#"):
            continue
        while line.endswith("\\") and i < len(lines):
            line = line[:-1] + " " + lines[i].strip()
            i += 1
        for part in split_commands(line):
            m = CARGO.search(part)
            # In a message, not a command.
            if m and not re.match(r"\s*[{(]?\s*(?:echo|printf)\s", part):
                out.append((start + 1, " ".join(part[m.start():].split())))
    return out


def is_locked(command: str) -> bool:
    return bool(LOCKED.search(re.split(r"\s--(?=\s|$)", command)[0]))


def check(root: pathlib.Path, allowed: dict[str, str]) -> tuple[list[str], int]:
    """(problems, number of cargo commands seen) for a packages/ directory."""
    problems = []
    seen = 0
    unlocked = set()
    for script in sorted(root.glob("*/**/*.sh")):
        package = script.relative_to(root).parts[0]
        for line, command in commands(script.read_text(encoding="utf-8", errors="replace")):
            seen += 1
            if is_locked(command):
                continue
            unlocked.add(package)
            if package not in allowed:
                problems.append(
                    f"{script.relative_to(root.parent)}:{line}: add --locked (or --frozen): {command}"
                )
    for package in sorted(set(allowed) - unlocked):
        problems.append(f"{package}: has no unlocked cargo build; remove it from UNLOCKED_ALLOWED")
    return problems, seen


def main() -> int:
    ap = argparse.ArgumentParser(description=__doc__.splitlines()[0])
    ap.add_argument("packages", type=pathlib.Path, help="the packages/ directory")
    problems, seen = check(ap.parse_args().packages, UNLOCKED_ALLOWED)
    if not seen:
        print("UNVERIFIED: no cargo build found")
        return 2
    for p in problems:
        print(f"FAIL {p}")
    print(f"checked {seen} cargo commands")
    if problems:
        return 1
    print("PASS")
    return 0


if __name__ == "__main__":
    sys.exit(main())
