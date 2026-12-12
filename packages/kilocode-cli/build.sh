#!/bin/sh
set -ex

# Upstream's tarball can contain filenames with brackets that trip the
# built-in extractor, so unpack with tar manually.
tar -xzf "v${MINIMAL_ARG_VERSION}.tar.gz"
tar -xzf "${MINIMAL_ARG_MODELS_DEV_REV}.tar.gz"
models_dir="$(pwd)/models.dev-${MINIMAL_ARG_MODELS_DEV_REV}"

# Render the pinned models.dev catalog to the JSON the build embeds, instead
# of fetching whatever models.dev serves at build time.
(
  cd "$models_dir"
  bun install --ignore-scripts
  cat > render-api.ts <<'TS'
import { generateCatalog, filterCatalogByModelType } from "./packages/core/src/index.ts"
const catalog = await generateCatalog(process.cwd())
const filtered = filterCatalogByModelType(catalog, "default")
await Bun.write(process.argv[2], JSON.stringify(filtered.providers))
TS
  bun render-api.ts "$models_dir/api.json"
)
export MODELS_DEV_API_JSON="$models_dir/api.json"
export KILO_DISABLE_MODELS_FETCH=1

cd "kilocode-${MINIMAL_ARG_VERSION}"

# Relax the packageManager pin to the bun pkgs ships, and point the build's
# runtime revision check at it.
bun_version="$(bun --version)"
sed -i "s/\"packageManager\": \"bun@[^\"]*\"/\"packageManager\": \"bun@${bun_version}\"/" package.json
bun_revision="$(bun -e 'console.log(Bun.revision)')"
sed -i "s/\"revision\": \"[^\"]*\"/\"revision\": \"${bun_revision}\"/" script/kilocode/bun.json

# Dependency install needs the network. Not --frozen-lockfile: the shipped bun
# resolves the committed lockfile differently, so the npm graph can float.
bun install --ignore-scripts

export KILO_VERSION="$MINIMAL_ARG_VERSION"
export KILO_CHANNEL="local"
# Use the running bun as the embedded runtime (upstream's Nix recipe does the
# same) and skip downloading a prebuilt bubblewrap.
export NIX_BUILD_TOP="$(pwd)"
export KILO_SKIP_BUNDLED_BWRAP=1

cd packages/opencode
bun --bun ./script/build.ts --single --skip-install

case "$(uname -m)" in
  x86_64)  DIST_ARCH=x64 ;;
  aarch64) DIST_ARCH=arm64 ;;
  *) echo "unsupported arch: $(uname -m)" >&2; exit 1 ;;
esac

# The binary locates its helper files (console assets, tree-sitter wasm,
# sandbox helpers) next to itself, so install the whole bin dir.
dest="$OUTPUT_DIR/usr/libexec/kilocode-cli"
mkdir -p "$dest" "$OUTPUT_DIR/usr/bin"
cp -r dist/@kilocode/cli-linux-${DIST_ARCH}/bin/. "$dest/"
# Drop the prebuilt apply-seccomp binary that upstream copies in from the npm
# package @anthropic-ai/sandbox-runtime. It is only used with a bundled
# bubblewrap, which this package does not ship.
rm -f "$dest/kilo-sandbox-seccomp"
# Drop external sourcemaps, which upstream emits for non-release builds.
find "$dest" -name '*.map' -delete
# Agent CLIs ship with auto-update and telemetry off by default. A caller's own
# value still wins: KILO_DISABLE_AUTOUPDATE=0 or KILO_TELEMETRY_LEVEL=all turns
# either back on. The binary finds its helper files from its real path, so the
# wrapper execs it there.
cat > "$OUTPUT_DIR/usr/bin/kilo" <<'EOF'
#!/bin/bash
: "${KILO_DISABLE_AUTOUPDATE:=1}"
: "${KILO_TELEMETRY_LEVEL:=off}"
export KILO_DISABLE_AUTOUPDATE KILO_TELEMETRY_LEVEL
exec /usr/libexec/kilocode-cli/kilo "$@"
EOF
chmod 0755 "$OUTPUT_DIR/usr/bin/kilo"
test -x "$OUTPUT_DIR/usr/bin/kilo"
