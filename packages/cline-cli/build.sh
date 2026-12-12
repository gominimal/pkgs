#!/bin/sh
set -ex

# Install the monorepo workspace dependencies (needs network). Lifecycle
# scripts are skipped: husky's `prepare` hook needs a git checkout.
bun install --frozen-lockfile --ignore-scripts

# The vendored third-party notices pin the bun version they describe and the
# build aborts on a mismatch. The notices file is not installed, so only the
# version pin is moved to the packaged bun.
sed -i "s/\"bunVersion\": *\"[^\"]*\"/\"bunVersion\": \"$(bun --version)\"/" \
  scripts/third-party-notices/bun-runtime/notices.json
grep -q "\"bunVersion\": \"$(bun --version)\"" scripts/third-party-notices/bun-runtime/notices.json

# The SDK embeds Date.now() as the runtime build epoch, which changes every
# build. Take it from SOURCE_DATE_EPOCH so the binary is reproducible.
sed -i 's/JSON.stringify(Date.now())/JSON.stringify(Number(process.env.SOURCE_DATE_EPOCH ?? 0) * 1000)/' sdk/packages/core/bun.mts
grep -q 'process.env.SOURCE_DATE_EPOCH' sdk/packages/core/bun.mts

# Build the SDK packages and the CLI, then compile the single linux binary
# for this machine. The build runs the binary's own smoke tests.
cd apps/cli
bun script/build.ts --single

case "$(uname -m)" in
  x86_64)  DIST_ARCH=x64 ;;
  aarch64) DIST_ARCH=arm64 ;;
  *) echo "unsupported arch: $(uname -m)" >&2; exit 1 ;;
esac

mkdir -p "$OUTPUT_DIR/usr/bin"
install -m 755 "dist/cli-linux-${DIST_ARCH}/bin/cline" "$OUTPUT_DIR/usr/bin/cline"
