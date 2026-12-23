#!/bin/sh
# cf: npm ci from the committed package.json + package-lock.json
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
prefix="$OUTPUT_DIR/usr/libexec/cf"
mkdir -p "$prefix"
cp package.json package-lock.json "$prefix/"
cd "$prefix"
npm ci --omit=dev

# Usage telemetry is on by default upstream. The wrapper turns it off unless the
# caller sets CF_SEND_TELEMETRY, which cf reads before its own saved preference.
# The build fails if upstream renames the bin or drops the variable.
test -x "$prefix/node_modules/.bin/cf"
grep -rqF CF_SEND_TELEMETRY "$prefix/node_modules/cf/dist"
# cf checks npm for a newer cf once a day, with no setting to stop it, by
# starting this script detached. Without the script the check does nothing.
rm "$prefix/node_modules/cf/dist/update-check-worker.mjs"
mkdir -p "$OUTPUT_DIR/usr/bin"
cat > "$OUTPUT_DIR/usr/bin/cf" <<'EOF'
#!/bin/bash
: "${CF_SEND_TELEMETRY:=false}"
export CF_SEND_TELEMETRY
exec /usr/libexec/cf/node_modules/.bin/cf "$@"
EOF
chmod 0755 "$OUTPUT_DIR/usr/bin/cf"
ln -s cf "$OUTPUT_DIR/usr/bin/cloudflare"
