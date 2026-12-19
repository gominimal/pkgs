#!/bin/sh
# wrangler: npm ci from the committed package.json + package-lock.json
# (gominimal/pkgs#755), the `pkgmgr import npm` flavor.
set -eu

# Reproducible install: `npm ci` from the committed package-lock.json pins
# the WHOLE transitive tree by version + integrity (the `npm install -g
# wrangler@<version>` this replaces re-resolved it at build time). Install into a
# package-PRIVATE libexec prefix (NOT the shared usr/lib/node_modules the node
# runtime owns) and expose the tool's own bins as PATH symlinks; the inner
# `#!/usr/bin/env node` shebang is served by coreutils(env)+node.
# Guard: the committed lock must pin the build.ncl version (the updater
# regenerates it on a bump; this catches a hand-edited version drift).
grep -qF "\"$MINIMAL_ARG_VERSION\"" package.json ||
  { echo "package.json does not pin $MINIMAL_ARG_VERSION — regenerate the lockfile" >&2; exit 1; }
prefix="$OUTPUT_DIR/usr/libexec/wrangler"
mkdir -p "$prefix"
cp package.json package-lock.json "$prefix/"
cd "$prefix"
npm ci --omit=dev

# Only the bins the outputs declare; `test -e` follows the link, so a renamed
# upstream bin fails here instead of shipping a dangling link.
mkdir -p "$OUTPUT_DIR/usr/bin"
for _tool in wrangler wrangler2 cf-wrangler; do
  ln -s "../libexec/wrangler/node_modules/.bin/$_tool" "$OUTPUT_DIR/usr/bin/$_tool"
  test -e "$OUTPUT_DIR/usr/bin/$_tool" || { echo "wrangler: npm ci did not install bin $_tool" >&2; exit 1; }
done
