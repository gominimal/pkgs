#!/bin/sh
# pi: npm ci from the committed package.json + package-lock.json
# (gominimal/pkgs#755), the `pkgmgr import npm` flavor.
set -eux

# `npm ci` installs exactly the locked tree, checked by sha512. It goes into a
# package-PRIVATE prefix (NOT the shared usr/lib/node_modules, which the node
# runtime owns) so the tool can't collide with it. The inner
# `#!/usr/bin/env node` shebang is served by coreutils(env)+node.
# Guard: the committed lock must pin the build.ncl version.
grep -qF "\"$MINIMAL_ARG_VERSION\"" package.json ||
  { echo "package.json does not pin $MINIMAL_ARG_VERSION — regenerate the lockfile" >&2; exit 1; }
prefix="$OUTPUT_DIR/usr/libexec/pi"
mkdir -p "$prefix"
cp package.json package-lock.json "$prefix/"
(cd "$prefix" && npm ci --omit=dev)

mkdir -p "$OUTPUT_DIR/usr/bin"
test -x "$prefix/node_modules/.bin/pi"

# Pi has no system-wide config path, so the wrapper passes the Minimal
# extension and skill when the integration package installs them. Set
# MINIMAL_PI_NO_PLUGIN=1 to opt out. Pi removes `--agent-dir <dir>` pairs and
# then reads a subcommand only from the first argument left, so the flags are not
# injected when that argument is one.
cat > "$OUTPUT_DIR/usr/bin/pi" << 'EOF'
#!/bin/bash
min_dir=/usr/share/pi/minimal
if [ -z "${MINIMAL_PI_NO_PLUGIN:-}" ] && [ -d "$min_dir" ]; then
  i=1
  while [ "${!i-}" = --agent-dir ]; do i=$((i + 2)); done
  case "${!i-}" in
    auth|install|remove|uninstall|update|list|config|mcp) ;;
    *) set -- -e "$min_dir/extension.ts" --skill "$min_dir/skills/minimal-sandbox" "$@" ;;
  esac
fi
exec /usr/libexec/pi/node_modules/.bin/pi "$@"
EOF
chmod +x "$OUTPUT_DIR/usr/bin/pi"
