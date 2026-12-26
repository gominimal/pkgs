#!/bin/bash
set -euo pipefail

# >>> pkgmgr npm-lock-patch (generated; regenerate with `pkgmgr lock-patch cline-cli`, never edit)
# npm-security-floors.patch moves entries of upstream's bun.lock to fixed releases; it is
# only valid for the exact lock it was generated from.
echo "61e591bec5e15a3482cafc729fef83a0978661eacd445d7f8d70f1267bc515d9  bun.lock" | sha256sum -c --status - || {
  echo "ERROR: upstream bun.lock changed; run: pkgmgr lock-patch cline-cli" >&2
  exit 1
}
patch -Np1 -i npm-security-floors.patch
# <<< pkgmgr npm-lock-patch

# Install the monorepo workspace dependencies (needs network). Lifecycle
# scripts are skipped: husky's `prepare` hook needs a git checkout.
bun install --frozen-lockfile --ignore-scripts

# The vendored Bun runtime notices pin the bun version they describe and the
# build aborts on a mismatch. Regenerating them needs Bun's source tree, so
# only the version pin is moved to the packaged bun: the installed notices
# list the components of Bun 1.4.2, the version they were written for.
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

mkdir -p "$OUTPUT_DIR/usr/bin" "$OUTPUT_DIR/usr/libexec/cline"
install -m 755 "dist/cli-linux-${DIST_ARCH}/bin/cline" "$OUTPUT_DIR/usr/libexec/cline/cline"

# The build writes the licence texts of every component the binary bundles
# (its bundler inputs, embedded assets and the Bun runtime) next to it.
install -D -m 644 "dist/cli-linux-${DIST_ARCH}/THIRD_PARTY_NOTICES.txt" \
  "$OUTPUT_DIR/usr/share/licenses/cline-cli/THIRD_PARTY_NOTICES.txt"
install -m 644 ../../LICENSE "$OUTPUT_DIR/usr/share/licenses/cline-cli/LICENSE"
grep -q '^url-template 2\.0\.8$' "$OUTPUT_DIR/usr/share/licenses/cline-cli/THIRD_PARTY_NOTICES.txt"

# The command turns off telemetry and the startup update check unless the
# caller has set the variables. CLINE_TELEMETRY_DISABLED (like DO_NOT_TRACK)
# is read by isTelemetryOptedOutGlobally, CLINE_NO_AUTO_UPDATE by
# autoUpdateOnStartup. `cline update` still works.
cat > "$OUTPUT_DIR/usr/bin/cline" << 'EOF'
#!/bin/bash
: "${CLINE_TELEMETRY_DISABLED:=1}"
: "${CLINE_NO_AUTO_UPDATE:=1}"
export CLINE_TELEMETRY_DISABLED CLINE_NO_AUTO_UPDATE
exec /usr/libexec/cline/cline "$@"
EOF
chmod 755 "$OUTPUT_DIR/usr/bin/cline"
