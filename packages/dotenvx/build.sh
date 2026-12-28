#!/bin/sh
set -ex

patch -Np1 -F0 -i undici-6.29.2.patch
patch -Np1 -F0 -i http-patched-undici.patch

# Install the sha256-pinned source release with upstream's package-lock.json,
# undici raised by the patch above (npm ci: exact versions, integrity-checked),
# production deps only. All 9 are pure JavaScript with no install scripts, so
# --ignore-scripts loses nothing.
# This is upstream's documented npm install, which runs the CLI on node-lts
# instead of the yao-pkg binary's embedded Node 20 (see build.ncl).
npm ci --omit=dev --ignore-scripts --no-audit --no-fund

# Older undici can skip TLS certificate checks (GHSA-2m5v-pch6-74hx). Fixed in
# 6.29.1 and 7.30.1; any other series needs a look at the advisory first.
node -e '
  const v = require("./node_modules/undici/package.json").version;
  const m = /^(6|7)\.(\d+)\.(\d+)$/.exec(v);
  const [b, c] = m && m[1] === "7" ? [30, 1] : [29, 1];
  if (!m || +m[2] < b || (+m[2] === b && +m[3] < c)) {
    console.error("undici " + v + " is not 6.29.1 or later, or 7.30.1 or later");
    process.exit(1);
  }
'

# dotenvx's requests must go through that undici, not the older copy built into
# @dotenvx/tooling (see http-patched-undici.patch). Loads tooling first, as the
# CLI does; the connection attempt itself is expected to fail.
node -e '
  Error.stackTraceLimit = 50;
  let stack = "no connection attempted";
  require("node:diagnostics_channel").subscribe("undici:client:beforeConnect", () => { stack = new Error().stack; });
  require("@dotenvx/tooling");
  const { http } = require("./src/lib/helpers/http");
  http("http://127.0.0.1:9/").catch(() => {}).then(() => {
    if (!stack.includes("/node_modules/undici/") || stack.includes("/@dotenvx/tooling/")) {
      console.error("dotenvx does not use node_modules/undici: " + stack);
      process.exit(1);
    }
  });
'

# Install into a package-PRIVATE prefix, NOT the shared usr/lib/node_modules the
# node runtime owns (#370, #751).
DEST="$OUTPUT_DIR/usr/libexec/dotenvx"
install -d "$DEST"
cp -R package.json LICENSE src node_modules "$DEST/"

# Expose the CLI as a relative PATH symlink into the private prefix. `test -e`
# follows the chain, so a moved upstream entry point fails the build here
# rather than shipping a dangling link.
install -d "$OUTPUT_DIR/usr/bin"
ln -s ../libexec/dotenvx/src/cli/dotenvx.js "$OUTPUT_DIR/usr/bin/dotenvx"
test -e "$OUTPUT_DIR/usr/bin/dotenvx" || { echo "dotenvx: src/cli/dotenvx.js missing" >&2; exit 1; }
