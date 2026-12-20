#!/bin/sh
set -ex

# Install the sha256-pinned registry tarball fetched as a Source (not the live
# name@version tag), so the exact audited artifact is what ships. The tarball's
# bundled npm-shrinkwrap.json locks the transitive dependency tree, keeping the
# build reproducible. Install into a package-PRIVATE prefix (NOT the shared
# usr/lib/node_modules, which the node runtime owns) so the tool can't collide
# with it. The inner `#!/usr/bin/env node` shebang is served by
# coreutils(env)+node.
npm install -g --prefix="$OUTPUT_DIR/usr/libexec/pi" \
  "pi-coding-agent-$MINIMAL_ARG_VERSION.tgz"

mkdir -p "$OUTPUT_DIR/usr/bin"
test -x "$OUTPUT_DIR/usr/libexec/pi/bin/pi"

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
exec /usr/libexec/pi/bin/pi "$@"
EOF
chmod +x "$OUTPUT_DIR/usr/bin/pi"
