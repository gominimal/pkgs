#!/usr/bin/env python3
"""Report-only: builds that use the network.

For each package a PR changes, this warns when its build.ncl newly declares
`needs.internet` (`internet = {}`), as GitHub warnings and a job-summary table.
It never fails the job. The goal is zero (gominimal/pkgs#419, #1370), so a new
one should be a choice someone made, not a default copied from another recipe.
Installs without a lockfile are js_lock_guard.py's.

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


def git_show(rev: str, path: str) -> str | None:
    r = subprocess.run(["git", "show", f"{rev}:{path}"], capture_output=True, text=True)
    return r.stdout if r.returncode == 0 else None


def changed_packages(base: str, head: str) -> list[str]:
    r = subprocess.run(
        ["git", "diff", "--name-only", base, head, "--", "packages/"],
        capture_output=True, text=True, check=True,
    )
    names = {p.split("/")[1] for p in r.stdout.split() if p.count("/") >= 2}
    return sorted(names)


def report(base: str, head: str) -> tuple[list[str], list[str]]:
    warnings, notices = [], []
    for pkg in changed_packages(base, head):
        ncl_path = f"packages/{pkg}/build.ncl"
        head_ncl, base_ncl = git_show(head, ncl_path), git_show(base, ncl_path)
        if head_ncl is not None and declares_internet(head_ncl):
            if base_ncl is None or not declares_internet(base_ncl):
                warnings.append(
                    f"file={ncl_path}::{pkg} newly declares needs.internet. Pin what the "
                    f"build fetches as Sources instead if you can (gominimal/pkgs#419, #1370)."
                )
            else:
                notices.append(f"{pkg}: declares needs.internet (already on main)")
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
    lines = ["## Network declarations", ""]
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
