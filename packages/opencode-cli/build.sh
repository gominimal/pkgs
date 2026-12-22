#!/bin/sh
set -ex

# Upstream's tarball contains filenames with brackets (e.g. `[...callback].ts`)
# that trip the built-in extractor, so unpack with tar manually.
tar -xzf "v${MINIMAL_ARG_VERSION}.tar.gz"
cd "opencode-${MINIMAL_ARG_VERSION}"

# Relax the packageManager pin to whatever bun version pkgs ships.
# Upstream pins an exact version; the build script's version gate uses a ^range
# so rewriting the pin to match our shipped bun is sufficient.
bun_version="$(bun --version)"
sed -i "s/\"packageManager\": \"bun@[^\"]*\"/\"packageManager\": \"bun@${bun_version}\"/" package.json

# Install monorepo dependencies (requires network access). NOT --frozen-lockfile:
# our shipped bun resolves upstream's committed lockfile differently and rejects
# it, and this install already network-fetches deps (so it isn't hermetic anyway),
# so let bun float the lockfile. Proper fix = a vendored, bun-version-matched
# bun.lock (tracked in a pkgs issue).
bun install --ignore-scripts

# The build script consults git for a channel name when these are unset;
# set them explicitly so it doesn't shell out to git in the sandbox.
export OPENCODE_VERSION="$MINIMAL_ARG_VERSION"
export OPENCODE_CHANNEL="local"

# Build a single-target native binary, matching the upstream nix recipe
# (nix/opencode.nix). opencode 2.x moved the CLI from packages/opencode to
# packages/cli, and its build.ts names the output dir cli-<os>-<arch>.
# --skip-web-ui: the embedded web UI is a Rust/WebAssembly bundle built
# with pwsh (packages/desktop/scripts/web.ps1). Without it the binary embeds
# an empty web archive: the CLI, TUI and server API work, and `opencode web`
# serves no UI. Upstream's nix package builds the same way.
cd packages/cli
bun --bun ./script/build.ts --single --skip-install --skip-web-ui

case "$(uname -m)" in
  x86_64)  DIST_ARCH=x64 ;;
  aarch64) DIST_ARCH=arm64 ;;
  *) echo "unsupported arch: $(uname -m)" >&2; exit 1 ;;
esac

mkdir -p "$OUTPUT_DIR/usr/bin"
install -m 755 "dist/cli-linux-${DIST_ARCH}/bin/opencode" "$OUTPUT_DIR/usr/bin/opencode"
