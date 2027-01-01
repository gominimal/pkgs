#!/usr/bin/env python3
"""Report-only: builds that use the network, and installs that float.

For each package a PR changes, this reports two things as GitHub warnings and
a job-summary table. It never fails the job.

1. A build.ncl that newly declares `needs.internet` (`internet = {}`).
   The goal is zero (gominimal/pkgs#419, #1370), so a new one should be a choice
   someone made, not a default copied from another recipe.
2. A build.sh whose JS install does not freeze its lockfile: `bun install` or
   `pnpm install` without `--frozen-lockfile`, `yarn install` without
   `--immutable` / `--frozen-lockfile`, or any `npm install` / `npm i`
   (`npm ci` from a committed lockfile is the frozen form). These resolve
   the dependency graph at build time, so two builds of one version can ship
   different code (gominimal/pkgs#755; kilocode-cli in #1980).

Only what the PR adds is a warning. A finding the base already had is listed
as a notice, so a version bump of an old recipe is not blamed for it.

Usage: network_decl_report.py <base-sha> <head-sha>
"""

from __future__ import annotations

import os
import re
import subprocess
import sys

INTERNET = re.compile(r"(^|[\s{,])internet\s*=\s*\{")

# (tool, install regex, flags any one of which makes it frozen)
INSTALLS: list[tuple[str, re.Pattern[str], tuple[str, ...]]] = [
    ("bun", re.compile(r"\bbun\s+(install|i)\b"), ("--frozen-lockfile",)),
    ("pnpm", re.compile(r"\bpnpm\s+(install|i)\b"), ("--frozen-lockfile",)),
    ("yarn", re.compile(r"\byarn\s+install\b"), ("--immutable", "--frozen-lockfile")),
    ("npm", re.compile(r"\bnpm\s+(install|i)\b"), ()),
]


def strip_comment(line: str, marker: str = "#") -> str:
    """Drop a trailing comment. Good enough for a report: a `#` inside a
    quoted string can hide the rest of a line, never invent a finding."""
    out, quote = [], None
    for ch in line:
        if quote:
            if ch == quote:
                quote = None
        elif ch in "\"'":
            quote = ch
        elif ch == marker:
            break
        out.append(ch)
    return "".join(out)


def declares_internet(ncl: str) -> bool:
    return any(INTERNET.search(strip_comment(line)) for line in ncl.splitlines())


def unfrozen_installs(sh: str) -> list[tuple[int, str, str]]:
    """(1-based line, tool, the line) for each install that floats. A
    backslash-continued command is read whole, so a flag on a later line
    counts."""
    found = []
    lines = sh.splitlines()
    i = 0
    while i < len(lines):
        start = i
        cmd = strip_comment(lines[i])
        while cmd.rstrip().endswith("\\") and i + 1 < len(lines):
            i += 1
            cmd = cmd.rstrip()[:-1] + " " + strip_comment(lines[i])
        for tool, pat, frozen in INSTALLS:
            if pat.search(cmd) and not any(f in cmd for f in frozen):
                found.append((start + 1, tool, lines[start].strip()))
                break
        i += 1
    return found


def git_show(rev: str, path: str) -> str | None:
    r = subprocess.run(["git", "show", f"{rev}:{path}"], capture_output=True, text=True)
    return r.stdout if r.returncode == 0 else None


def merge_base(base: str, head: str) -> str:
    """Where the PR branched off. Comparing with the tip of main instead would
    blame the PR for what main changed since."""
    r = subprocess.run(["git", "merge-base", base, head], capture_output=True, text=True, check=True)
    return r.stdout.strip()


def changed_packages(base: str, head: str) -> list[str]:
    r = subprocess.run(
        ["git", "diff", "--name-only", base, head, "--", "packages/"],
        capture_output=True, text=True, check=True,
    )
    names = {p.split("/")[1] for p in r.stdout.split() if p.count("/") >= 2}
    return sorted(names)


def report(base: str, head: str) -> tuple[list[str], list[str]]:
    warnings, notices = [], []
    base = merge_base(base, head)
    for pkg in changed_packages(base, head):
        ncl_path, sh_path = f"packages/{pkg}/build.ncl", f"packages/{pkg}/build.sh"
        head_ncl, base_ncl = git_show(head, ncl_path), git_show(base, ncl_path)
        if head_ncl is not None and declares_internet(head_ncl):
            if base_ncl is None or not declares_internet(base_ncl):
                warnings.append(
                    f"file={ncl_path}::{pkg} newly declares needs.internet. Pin what the "
                    f"build fetches as Sources instead if you can (gominimal/pkgs#419, #1370)."
                )
            else:
                notices.append(f"{pkg}: declares needs.internet (already on main)")
        head_sh, base_sh = git_show(head, sh_path), git_show(base, sh_path)
        if head_sh is None:
            continue
        before = {line for _, _, line in unfrozen_installs(base_sh or "")}
        for lineno, tool, line in unfrozen_installs(head_sh):
            if line in before:
                notices.append(f"{pkg}: unfrozen {tool} install (already on main): {line}")
            else:
                warnings.append(
                    f"file={sh_path},line={lineno}::{pkg}: this {tool} install does not "
                    f"freeze its lockfile, so the dependency graph floats between builds "
                    f"(gominimal/pkgs#755): {line}"
                )
    return warnings, notices


def main(argv: list[str]) -> int:
    if len(argv) != 3:
        print(__doc__, file=sys.stderr)
        return 0
    try:
        warnings, notices = report(argv[1], argv[2])
    except Exception as e:  # report-only: say so, never fail the job
        print(f"::warning::network-decl-report could not run: {e}")
        return 0
    for w in warnings:
        print(f"::warning {w}")
    summary = os.environ.get("GITHUB_STEP_SUMMARY")
    lines = ["## Network declarations and unfrozen installs", ""]
    if not warnings and not notices:
        lines.append("Nothing to report for the packages this PR changes.")
    for w in warnings:
        lines.append(f"- ⚠ {w.split('::', 1)[1]}")
    for n in notices:
        lines.append(f"- {n}")
    text = "\n".join(lines) + "\n"
    if summary:
        with open(summary, "a", encoding="utf-8") as f:
            f.write(text)
    else:
        print(text)
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv))
