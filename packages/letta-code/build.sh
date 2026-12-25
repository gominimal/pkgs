#!/bin/sh
set -eu

srcdir="$PWD"

# Skip the type declaration step (only the JS bundles are installed) and stamp
# BUILD_TIME from SOURCE_DATE_EPOCH.
sed -i -e 's/await Bun.\$`bunx tsc -p tsconfig.types.json`;/;/' \
  -e 's/^rewriteDeclarationAliases(join(__dirname, "dist\/types"));/;/' build.js
sed -i 's/BUILD_TIME: JSON.stringify(new Date().toISOString())/BUILD_TIME: JSON.stringify(new Date(Number(process.env.SOURCE_DATE_EPOCH || 0) * 1000).toISOString())/' build.js
grep -q 'SOURCE_DATE_EPOCH' build.js

# >>> pkgmgr npm-lock-patch (generated; regenerate with `pkgmgr lock-patch letta-code`, never edit)
# npm-security-floors.patch moves entries of upstream's bun.lock to fixed releases; it is
# only valid for the exact lock it was generated from.
echo "3d23a0b6ae85705a5389653091848008d042174c43c0017308836d1455c60893  bun.lock" | sha256sum -c --status - || {
  echo "ERROR: upstream bun.lock changed; run: pkgmgr lock-patch letta-code" >&2
  exit 1
}
patch -Np1 -i npm-security-floors.patch
# <<< pkgmgr npm-lock-patch

# Dependencies come from the committed bun.lock. Install scripts stay off;
# node-pty is compiled below and postinstall-patches.js runs from `build`.
bun install --linker=hoisted --frozen-lockfile --ignore-scripts
bun run build

# Runtime tree: production dependencies only, from the same lockfile.
lib="$OUTPUT_DIR/usr/libexec/letta-code"
mkdir -p "$lib"
cp package.json bun.lock "$lib/"
cp -r letta.js dist skills vendor scripts docs LICENSE README.md "$lib/"
cp image-resize-worker.js image-resize.js cursor-worker.js "$lib/"
mkdir -p "$lib/assets"
cp assets/tutor-profile.png "$lib/assets/"
rm -rf "$lib/dist/types"

cd "$lib"
bun install --production --linker=hoisted --frozen-lockfile --ignore-scripts
rm bun.lock

# Native addons are compiled here with determinism flags.
export CC=gcc
export CXX=g++
export CFLAGS="-O2 -gno-record-gcc-switches -ffile-prefix-map=$lib=/builddir"
export CXXFLAGS="$CFLAGS"
export LDFLAGS="-Wl,--build-id=none"

# node-pty ships prebuilds for macOS and Windows only; build the Linux addon.
npm_dir="$(dirname "$(dirname "$(readlink -f "$(command -v npm)")")")"
node_gyp="$npm_dir/node_modules/node-gyp/bin/node-gyp.js"
(cd node_modules/node-pty && node "$node_gyp" rebuild --nodedir=/usr)
find node_modules/node-pty/build -mindepth 1 -maxdepth 1 ! -name Release -exec rm -rf {} +
find node_modules/node-pty/build/Release -mindepth 1 -maxdepth 1 ! -name '*.node' -exec rm -rf {} +
rm -rf node_modules/node-pty/prebuilds

# sharp is built from source against the system libvips. The prebuilt
# @img/sharp-* addons and bundled libvips are removed.
# The sharp, node-addon-api and node-gyp sources come from
# sharp-package-lock.json, whose integrity hashes npm verifies; the sharp
# version must equal the one bun.lock resolved.
sharp_version="$(node -p 'require("./node_modules/sharp/package.json").version')"
if [ "$sharp_version" != "$MINIMAL_ARG_SHARP_VERSION" ]; then
  echo "sharp $sharp_version in bun.lock differs from pinned $MINIMAL_ARG_SHARP_VERSION" >&2
  exit 1
fi
staging="$(mktemp -d)"
(
  cd "$staging"
  cp "$srcdir/sharp-package.json" package.json
  cp "$srcdir/sharp-package-lock.json" package-lock.json
  npm ci --ignore-scripts --omit=optional
  export PATH="$staging/node_modules/.bin:$PATH"
  cd node_modules/sharp
  glib_inc=""
  for i in $(pkg-config --cflags-only-I glib-2.0 gobject-2.0); do
    glib_inc="${glib_inc:+$glib_inc:}${i#-I}"
  done
  export CPATH="$glib_inc"
  export LIBRARY_PATH=/usr/lib
  export CFLAGS="$CFLAGS -ffile-prefix-map=$staging=/builddir $(pkg-config --cflags glib-2.0 gobject-2.0)"
  export CXXFLAGS="$CFLAGS"
  export LDFLAGS="$LDFLAGS $(pkg-config --libs glib-2.0 gobject-2.0)"
  node install/build.js
  find src/build -mindepth 1 -maxdepth 1 ! -name Release -exec rm -rf {} +
  find src/build/Release -mindepth 1 -maxdepth 1 ! -name '*.node' -exec rm -rf {} +
)
rm -rf node_modules/sharp
cp -r "$staging/node_modules/sharp" node_modules/sharp
rm -rf "$staging"
find node_modules/@img -mindepth 1 -maxdepth 1 -name 'sharp-*' -exec rm -rf {} +
node -e '
const s = require(process.argv[1]);
const addon = Object.keys(require.cache).find((f) => f.endsWith(".node"));
if (!addon || !addon.includes("/src/build/Release/")) throw new Error("sharp did not load its source-built addon: " + addon);
if (!s.versions.vips) throw new Error("sharp loaded without libvips");
' "$PWD/node_modules/sharp"

# The Cursor SDK platform packages carry prebuilt ripgrep, sandbox and
# tree-sitter binaries; they are not shipped. ripgrep is a runtime dependency.
rm -rf node_modules/@cursor/sdk-*
find node_modules/.bin -xtype l -delete

# Telemetry (src/telemetry/index.ts reads LETTA_CODE_TELEM) and the update
# check (src/updater/auto-update.ts reads DISABLE_AUTOUPDATER) are off unless
# the caller sets the variable. The entry script keeps its own path, so node
# resolves node_modules next to it.
mkdir -p "$OUTPUT_DIR/usr/bin"
cat > "$OUTPUT_DIR/usr/bin/letta" << 'EOF'
#!/bin/bash
: "${LETTA_CODE_TELEM:=0}"
: "${DISABLE_AUTOUPDATER:=1}"
export LETTA_CODE_TELEM DISABLE_AUTOUPDATER
exec /usr/libexec/letta-code/dist/letta.js "$@"
EOF
chmod +x "$OUTPUT_DIR/usr/bin/letta"
test -x "$OUTPUT_DIR/usr/libexec/letta-code/dist/letta.js"

# Fail closed: the only native objects shipped are the two compiled above.
unexpected="$(find "$OUTPUT_DIR" \( -name '*.node' -o -name '*.so' -o -name '*.so.*' \) \
  ! -path "$lib/node_modules/node-pty/build/Release/pty.node" \
  ! -path "$lib/node_modules/sharp/src/build/Release/sharp-*.node")"
if [ -n "$unexpected" ]; then
  echo "unexpected native objects in output:" >&2
  echo "$unexpected" >&2
  exit 1
fi
test -f "$lib/node_modules/node-pty/build/Release/pty.node"
ls "$lib"/node_modules/sharp/src/build/Release/sharp-*.node > /dev/null
