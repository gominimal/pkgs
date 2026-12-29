#!/bin/sh
# lerna: npm ci from the committed package.json + package-lock.json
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
prefix="$OUTPUT_DIR/usr/libexec/lerna"
mkdir -p "$prefix"
cp package.json package-lock.json "$prefix/"
cd "$prefix"
npm ci --omit=dev

# package.json forces tar 8 (security fixes), and pacote still calls tar 7's API.
grep -qF '"tar": "^7' node_modules/pacote/package.json || {
  echo "ERROR: pacote no longer asks for tar 7. Delete pacote-tar-8.patch with its build_deps entry" >&2
  echo "       and this step. Remove the tar override from package.json only when nothing in" >&2
  echo "       package-lock.json asks for tar 7 any more (lerna pins one itself)." >&2
  exit 1
}
patch -d node_modules/pacote -Np1 -F0 --no-backup-if-mismatch -i "$src/pacote-tar-8.patch"
node "$src/check-archives.mjs" "$prefix"

# Only the bins the outputs declare; `test -e` follows the link, so a renamed
# upstream bin fails here instead of shipping a dangling link.
mkdir -p "$OUTPUT_DIR/usr/bin"
for _tool in lerna; do
  ln -s "../libexec/lerna/node_modules/.bin/$_tool" "$OUTPUT_DIR/usr/bin/$_tool"
  test -e "$OUTPUT_DIR/usr/bin/$_tool" || { echo "lerna: npm ci did not install bin $_tool" >&2; exit 1; }
done
