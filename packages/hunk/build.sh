#!/bin/bash
set -euo pipefail

mkdir -p .bun-tmp .bun-install
export BUN_TMPDIR="$PWD/.bun-tmp"
export BUN_INSTALL="$PWD/.bun-install"

# >>> pkgmgr npm-lock-patch (generated; regenerate with `pkgmgr lock-patch hunk`, never edit)
# npm-security-floors.patch moves entries of upstream's bun.lock to fixed releases; it is
# only valid for the exact lock it was generated from.
echo "b0b7c7a46a132faaef68136efb22ef95785a7e4278968f6269204e0811badd49  bun.lock" | sha256sum -c --status - || {
  echo "ERROR: upstream bun.lock changed; run: pkgmgr lock-patch hunk" >&2
  exit 1
}
patch -Np1 -i npm-security-floors.patch
# <<< pkgmgr npm-lock-patch

bun install --frozen-lockfile --ignore-scripts

# 0.22.0 restructured the repo into a bun workspace monorepo: the app moved
# from ./src to packages/hunk/src, and the root package.json became
# @hunk/workspace with `workspaces: ["packages/*"]`. Upstream's own scripts
# agree — "start": "bun run packages/hunk/src/main.tsx".
bun build --compile ./packages/hunk/src/main.tsx --outfile hunk

mkdir -p "$OUTPUT_DIR/usr/bin"
install -m 755 hunk "$OUTPUT_DIR/usr/bin/hunk"
ln -s hunk "$OUTPUT_DIR/usr/bin/hunkdiff"
