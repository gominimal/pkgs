#!/bin/sh
# typescript-language-server: npm ci from the committed package.json +
# package-lock.json (gominimal/pkgs#755), the `pkgmgr import npm` flavor.
set -eu

# Reproducible install: `npm ci` from the committed package-lock.json pins
# the WHOLE tree by version + integrity (the `npm install -g` this replaces
# re-resolved it at build time). package.json holds two pins: the server
# (bumped by the updater) and typescript@5.9.3, a companion the updater leaves
# alone. TypeScript 7 (the native rewrite) dropped the `tsserver` bin, so the
# server's tsserver stays on the latest 5.x.
#
# Install into a package-PRIVATE libexec prefix (NOT the shared
# usr/lib/node_modules the node runtime owns) and expose only
# typescript-language-server and tsserver on PATH: the bundled 5.9.3 tsc would
# collide with the typescript package's /usr/bin/tsc in any box with both.
# The inner `#!/usr/bin/env node` shebang is served by coreutils(env)+node.
# Guard: the committed lock must pin the build.ncl version (the updater
# regenerates it on a bump; this catches a hand-edited version drift).
grep -qF "\"typescript-language-server\": \"$MINIMAL_ARG_VERSION\"" package.json ||
  { echo "package.json does not pin typescript-language-server $MINIMAL_ARG_VERSION — regenerate the lockfile" >&2; exit 1; }
prefix="$OUTPUT_DIR/usr/libexec/typescript-language-server"
mkdir -p "$prefix"
cp package.json package-lock.json "$prefix/"
cd "$prefix"
npm ci --omit=dev

# Only the bins the outputs declare; `test -e` follows the link, so a renamed
# upstream bin fails here instead of shipping a dangling link.
mkdir -p "$OUTPUT_DIR/usr/bin"
for _tool in typescript-language-server tsserver; do
  ln -s "../libexec/typescript-language-server/node_modules/.bin/$_tool" "$OUTPUT_DIR/usr/bin/$_tool"
  test -e "$OUTPUT_DIR/usr/bin/$_tool" || { echo "typescript-language-server: npm ci did not install bin $_tool" >&2; exit 1; }
done
