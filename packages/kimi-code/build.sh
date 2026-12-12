#!/bin/sh
set -eu

export CC=gcc
export CXX=g++

# pnpm 12 here, upstream pins pnpm 10 through packageManager; build with ours.
# Dependency build scripts stay off (--ignore-scripts), so unreviewed builds
# are a warning, and the pre-script dependency check must not reinstall.
export PNPM_CONFIG_STRICT_DEP_BUILDS=false
export PNPM_CONFIG_VERIFY_DEPS_BEFORE_RUN=false
export PNPM_CONFIG_PM_ON_FAIL=ignore
export PNPM_CONFIG_MANAGE_PACKAGE_MANAGER_VERSIONS=false
export PNPM_CONFIG_STORE_DIR="${XDG_DATA_HOME:-$HOME/.local/share}/pnpm/store"

pnpm install --frozen-lockfile --ignore-scripts

# Workspace libraries, then the CLI. The CLI's prebuild builds the vis web
# bundle and the desktop renderer's web variant and embeds them.
pnpm run build:packages
pnpm --filter @moonshot-ai/kimi-code run build

# The checked-in Linux clipboard helper is a prebuilt binary; rebuild it from
# its C source and ship only the Linux target. The upstream script passes its
# own flags and reads only CC, so the determinism flags go in through a wrapper.
cat > detcc <<EOF
#!/bin/sh
exec gcc -ffile-prefix-map=$(pwd)=/builddir -gno-record-gcc-switches -Wl,--build-id=none "\$@"
EOF
chmod 0755 detcc
CC="$(pwd)/detcc" bash packages/pi-tui/native/linux/build.sh
case "$(uname -m)" in
  x86_64) arch=x64 ;;
  aarch64) arch=arm64 ;;
  *) echo "unsupported arch: $(uname -m)" >&2; exit 1 ;;
esac

app=apps/kimi-code
PREFIX=$OUTPUT_DIR/usr/libexec/kimi-code
install -d "$PREFIX/native/linux/prebuilds/linux-$arch" "$OUTPUT_DIR/usr/bin"
cp -R "$app/dist" "$PREFIX/dist"
cp -R "$app/web-dist" "$PREFIX/web-dist"
install -m 0644 "$app/package.json" "$PREFIX/package.json"
install -m 0755 "packages/pi-tui/native/linux/prebuilds/linux-$arch/linux-platform-x11.node" \
  "$PREFIX/native/linux/prebuilds/linux-$arch/"
chmod 0755 "$PREFIX/dist/main.mjs"

# Telemetry and the update check are off unless the caller sets the variables.
# The entry point keeps its real path, so it finds web-dist and native/ next to
# itself.
cat > "$OUTPUT_DIR/usr/bin/kimi" <<'EOF'
#!/bin/bash
: "${KIMI_DISABLE_TELEMETRY:=1}"
: "${KIMI_CODE_NO_AUTO_UPDATE:=1}"
export KIMI_DISABLE_TELEMETRY KIMI_CODE_NO_AUTO_UPDATE
exec /usr/libexec/kimi-code/dist/main.mjs "$@"
EOF
chmod 0755 "$OUTPUT_DIR/usr/bin/kimi"

# The only native code shipped is the helper compiled above.
unexpected=$(find "$OUTPUT_DIR" \( -name '*.so' -o -name '*.so.*' -o -name '*.node' \) \
  ! -path "$PREFIX/native/linux/prebuilds/linux-$arch/linux-platform-x11.node")
find "$OUTPUT_DIR" \( -name '*.so' -o -name '*.so.*' -o -name '*.node' \) >&2
if [ -n "$unexpected" ]; then
  echo "unexpected native files in output:" >&2
  echo "$unexpected" >&2
  exit 1
fi
