#!/bin/sh
# bash-language-server: npm ci from the committed package.json + package-lock.json
# (gominimal/pkgs#755), the `pkgmgr import npm` flavor.
set -eu

# Reproducible install: `npm ci` from the committed package-lock.json pins
# the WHOLE transitive tree by version + integrity. Install into a
# package-PRIVATE libexec prefix (NOT the shared usr/lib/node_modules the node
# runtime owns) and expose the tool's own bins as PATH symlinks; the inner
# `#!/usr/bin/env node` shebang is served by coreutils(env)+node.
# Guard: the committed lock must pin the build.ncl version (the updater
# regenerates it on a bump; this catches a hand-edited version drift).
grep -qF "\"$MINIMAL_ARG_VERSION\"" package.json ||
  { echo "package.json does not pin $MINIMAL_ARG_VERSION — regenerate the lockfile" >&2; exit 1; }
src=$(pwd)
prefix="$OUTPUT_DIR/usr/libexec/bash-language-server"
mkdir -p "$prefix"
cp package.json package-lock.json "$prefix/"
cd "$prefix"
npm ci --omit=dev

# package.json forces zod 4 (a security fix), and this release is written for zod 3.
grep -qF '"zod": "3' node_modules/bash-language-server/package.json || {
  echo "ERROR: bash-language-server no longer asks for zod 3. Delete zod-4.patch with its build_deps entry" >&2
  echo "       and this step, and remove the zod override from package.json." >&2
  exit 1
}
patch -d node_modules/bash-language-server -Np1 -F0 --no-backup-if-mismatch -i "$src/zod-4.patch"
node "$src/check-config.mjs" "$prefix"

# Only the bins the outputs declare; `test -e` follows the link, so a renamed
# upstream bin fails here instead of shipping a dangling link.
mkdir -p "$OUTPUT_DIR/usr/bin"
for _tool in bash-language-server; do
  ln -s "../libexec/bash-language-server/node_modules/.bin/$_tool" "$OUTPUT_DIR/usr/bin/$_tool"
  test -e "$OUTPUT_DIR/usr/bin/$_tool" || { echo "bash-language-server: npm ci did not install bin $_tool" >&2; exit 1; }
done
