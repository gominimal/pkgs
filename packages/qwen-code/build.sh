#!/bin/sh
set -eu

# Upstream pins "packageManager": "pnpm@11.24.0"; build with the packaged pnpm
# instead of letting it download that one.
export PNPM_CONFIG_PM_ON_FAIL=ignore
export PNPM_CONFIG_MANAGE_PACKAGE_MANAGER_VERSIONS=false
export PNPM_CONFIG_STRICT_DEP_BUILDS=false
export PNPM_CONFIG_VERIFY_DEPS_BEFORE_RUN=false
export PNPM_CONFIG_STORE_DIR="${XDG_DATA_HOME:-$HOME/.local/share}/pnpm/store"
export NODE_OPTIONS="--max-old-space-size=6144"

# Lifecycle scripts stay off (they download browsers and native addons); the
# two patches the build needs are applied by hand below.
pnpm install --frozen-lockfile --ignore-scripts
pnpm exec patch-package

# Native helpers, built from the source upstream ships beside its prebuilt
# copies (see build.ncl). Every prebuilt copy is deleted first, so none can
# reach dist/ by way of copy_bundle_assets.
case "$(uname -m)" in
  x86_64) NATIVE=x64 ;;
  aarch64) NATIVE=arm64 ;;
  *) echo "qwen-code: unsupported arch $(uname -m)" >&2; exit 1 ;;
esac
rm -rf packages/core/vendor/session-scan/*-* packages/core/vendor/landlock-run/*-*
export CC=gcc
export CARGO_TARGET_X86_64_UNKNOWN_LINUX_GNU_LINKER=gcc
export CARGO_TARGET_AARCH64_UNKNOWN_LINUX_GNU_LINKER=gcc
node scripts/build_session_scan.mjs "$NATIVE-linux"
node scripts/build_landlock_run.mjs "$NATIVE"

node scripts/generate-git-commit-info.js
# The generator stamps the current year into a license comment that the bundle keeps.
sed -i 's/Copyright [0-9]\{4\} Google LLC/Copyright 2026 Google LLC/' packages/cli/src/generated/git-commit.ts
grep -q 'Copyright 2026 Google LLC' packages/cli/src/generated/git-commit.ts
pnpm -r --filter "{./packages/cli}..." \
  --filter @qwen-code/node-repl-mcp \
  --filter @qwen-code/channel-plugin-example \
  --filter @qwen-code/generated-ui \
  --filter @qwen-code/web-shell \
  run build
node esbuild.config.js
node scripts/copy_bundle_assets.js

# Drop the prebuilt vendored assets (see build.ncl); keep the two helpers built
# above, and check that they are all dist/vendor holds.
rm -rf dist/vendor/ripgrep dist/vendor/tree-sitter dist/opentui-assets
vendored="$(cd dist/vendor && find . -type f | sort | tr '\n' ' ')"
expected="./landlock-run/$NATIVE-linux/qwen-landlock-run ./session-scan/$NATIVE-linux/qwen-session-scan "
if [ "$vendored" != "$expected" ]; then
  echo "qwen-code: unexpected dist/vendor contents: $vendored" >&2
  exit 1
fi
cmp dist/vendor/session-scan/$NATIVE-linux/qwen-session-scan packages/core/vendor/session-scan/$NATIVE-linux/qwen-session-scan
cmp dist/vendor/landlock-run/$NATIVE-linux/qwen-landlock-run packages/core/vendor/landlock-run/$NATIVE-linux/qwen-landlock-run

LIBEXEC="$OUTPUT_DIR/usr/libexec/qwen-code"
mkdir -p "$LIBEXEC" "$OUTPUT_DIR/usr/bin" "$OUTPUT_DIR/usr/share/licenses/qwen-code"
cp -R dist/. "$LIBEXEC/"
cp scripts/cli-entry.js "$LIBEXEC/cli-entry.js"
printf '{"name":"@qwen-code/qwen-code","version":"%s","type":"module","main":"cli.js","bin":{"qwen":"cli-entry.js"}}\n' \
  "$MINIMAL_ARG_VERSION" > "$LIBEXEC/package.json"
chmod 0755 "$LIBEXEC/cli-entry.js"
ln -s ../libexec/qwen-code/cli-entry.js "$OUTPUT_DIR/usr/bin/qwen"
test -e "$OUTPUT_DIR/usr/bin/qwen"
mkdir -p "$OUTPUT_DIR/etc/qwen-code"
cp system-defaults.json "$OUTPUT_DIR/etc/qwen-code/system-defaults.json"
cp LICENSE "$OUTPUT_DIR/usr/share/licenses/qwen-code/LICENSE"

if find "$OUTPUT_DIR" \( -name '*.so' -o -name '*.so.*' -o -name '*.node' \) | grep -q .; then
  echo "prebuilt native libraries in output:" >&2
  find "$OUTPUT_DIR" \( -name '*.so' -o -name '*.so.*' -o -name '*.node' \) >&2
  exit 1
fi
