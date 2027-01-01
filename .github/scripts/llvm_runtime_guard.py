#!/usr/bin/env python3
"""llvm-runtime guard: runtime deps take llvm's libraries from llvm-runtime.

A subset dependency does not fetch only its outputs: the client downloads the
parent's WHOLE build and cuts the subset out locally, and the closure takes in
every runtime_dep of the parent. So `subsetOf llvm ["libllvm"]` costs a session
the whole compiler suite (about 250 MB compressed) to get one library.
packages/llvm-runtime ships the shared libraries and clang's builtin headers,
and packages/clangd ships clangd.

This guard reads every .ncl under packages/ and rejects, inside every
`runtime_deps` field, any use of `llvm`: whole, a `subsetOf`, or an inline
import. A package that RUNS llvm's programs (clang, lld, ...) goes in ALLOWED
with the reason; an entry whose package no longer takes llvm fails as stale.

build_deps, test_deps and tests are not checked: building with llvm is what llvm
is for. `llvm` means the identifier bound to `import ".../llvm/build.ncl"`, not
llvm-runtime or a versioned llvm-<N>. Comments and strings are ignored. The
parsing is gcc_runtime_guard.py's.

Usage: llvm_runtime_guard.py [REPO_ROOT]   (default: the current directory)

Exit codes: 0 = PASS, 1 = violations found, 2 = UNVERIFIED (no packages, or too
few runtime_deps fields parsed to trust the scan).
"""

from __future__ import annotations

import argparse
import os
import re
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from gcc_runtime_guard import (  # noqa: E402
    IDENT_CHARS,
    MIN_RUNTIME_FIELDS,
    RUNTIME_FIELD,
    field_end,
    package_of,
    strip,
)

# Package directory name -> which llvm programs it runs.
ALLOWED: dict[str, str] = {
    "emscripten": "emcc runs clang, wasm-ld and llvm-ar",
    "ghc-9.6.7": "on arm64 its settings name ld.lld as the linker and object merger",
}
LLVM_IMPORT = re.compile(r"""import\s+"(?:[^"]*/)?llvm/build\.ncl\"""")
LET_LLVM = re.compile(
    rf"""\blet\s+([A-Za-z_][{IDENT_CHARS}]*)\s*=\s*import\s+"(?:[^"]*/)?llvm/build\.ncl\""""
)


def scan_text(text: str) -> tuple[int, list[tuple[int, str]]]:
    """(runtime_deps fields seen, [(line, what was found)])."""
    with_strings = strip(text, keep_strings=True)
    code = strip(text, keep_strings=False)
    names = sorted(set(LET_LLVM.findall(with_strings)))
    findings = []
    fields = 0
    for m in RUNTIME_FIELD.finditer(code):
        fields += 1
        lo, hi = m.end(), field_end(code, m.end())

        def line_of(off: int) -> int:
            return text.count("\n", 0, lo + off) + 1

        for imp in LLVM_IMPORT.finditer(with_strings[lo:hi]):
            findings.append((line_of(imp.start()), "an inline import of llvm/build.ncl"))
        for name in names:
            tok = re.compile(rf"(?<![{IDENT_CHARS}.])(subsetOf\s+)?{re.escape(name)}(?![{IDENT_CHARS}.])")
            for t in tok.finditer(code[lo:hi]):
                what = f"`subsetOf {name}`" if t.group(1) else f"whole `{name}`"
                findings.append((line_of(t.start()), what))
    return fields, findings


def scan_repo(root: str) -> tuple[int, int, dict[str, list[str]]]:
    """(files, runtime_deps fields, {package: [problem]})."""
    problems: dict[str, list[str]] = {}
    used: set[str] = set()
    files = fields = 0
    for dirpath, dirnames, filenames in os.walk(os.path.join(root, "packages")):
        dirnames.sort()
        for fn in sorted(filenames):
            if not fn.endswith(".ncl"):
                continue
            path = os.path.join(dirpath, fn)
            rel = os.path.relpath(path, root)
            pkg = package_of(rel)
            with open(path, encoding="utf-8") as f:
                n, found = scan_text(f.read())
            files += 1
            fields += n
            for line, what in found:
                if pkg in ALLOWED:
                    used.add(pkg)
                    continue
                problems.setdefault(pkg, []).append(
                    f"{rel}:{line}: {what} in runtime_deps; take `subsetOf llvm-runtime [...]` for the "
                    "libraries or `clangd` for clangd, or add the package to ALLOWED with the llvm "
                    "programs it runs"
                )
    for pkg in sorted(set(ALLOWED) - used):
        problems.setdefault(pkg, []).append(
            f"stale-allowlist: ALLOWED[{pkg!r}] but no runtime_deps of it takes llvm; remove the entry"
        )
    return files, fields, problems


def main(argv: list[str] | None = None) -> int:
    ap = argparse.ArgumentParser(description=__doc__.split("\n", 1)[0])
    ap.add_argument("root", nargs="?", default=".", help="pkgs checkout (default: .)")
    ap.add_argument("--min-fields", type=int, default=MIN_RUNTIME_FIELDS, help=argparse.SUPPRESS)
    args = ap.parse_args(argv)

    if not os.path.isdir(os.path.join(args.root, "packages")):
        print(f"UNVERIFIED: no packages/ under {args.root}", file=sys.stderr)
        return 2
    files, fields, problems = scan_repo(args.root)
    if fields < args.min_fields:
        print(f"UNVERIFIED: parsed only {fields} runtime_deps fields in {files} files", file=sys.stderr)
        return 2
    for pkg in sorted(problems):
        for p in problems[pkg]:
            print(f"::error title=llvm-runtime guard ({pkg})::{p}")
    verdict = f"{len(problems)} package(s) FAIL" if problems else "PASS"
    text = f"## llvm-runtime guard: {verdict} ({files} files, {fields} runtime_deps)\n"
    text += "".join(f"- `{pkg}`: {p}\n" for pkg in sorted(problems) for p in problems[pkg])
    print(text)
    summary = os.environ.get("GITHUB_STEP_SUMMARY")
    if summary:
        with open(summary, "a", encoding="utf-8") as f:
            f.write(text)
    return 1 if problems else 0


if __name__ == "__main__":
    sys.exit(main())
