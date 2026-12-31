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

# --- libopentui.so from source -------------------------------------------------
case "$(uname -m)" in
  x86_64)  DIST_ARCH=x64;   ZIG_ARCH=x86_64 ;;
  aarch64) DIST_ARCH=arm64; ZIG_ARCH=aarch64 ;;
  *) echo "unsupported arch: $(uname -m)" >&2; exit 1 ;;
esac
OPENCODE_DIR="$PWD"
OPENTUI_DIR="$PWD/../opentui-${MINIMAL_ARG_OPENTUI_VERSION}"

# The JavaScript half comes from npm and calls the library by a fixed set of
# functions, so both must be the same version.
core_pkgs="$(find node_modules packages/*/node_modules -path '*/@opentui/core/package.json')"
[ -n "$core_pkgs" ] || { echo "ERROR: bun installed no @opentui/core" >&2; exit 1; }
for p in $core_pkgs; do
  v="$(bun -p 'require(process.argv[1]).version' "$PWD/$p")"
  [ "$v" = "$MINIMAL_ARG_OPENTUI_VERSION" ] || {
    echo "ERROR: opencode uses @opentui/core $v; set opentui_version and its sha256 in build.ncl to match" >&2
    exit 1
  }
done

tar -xzf "../v${MINIMAL_ARG_OPENTUI_VERSION}.tar.gz" -C ..
cd "$OPENTUI_DIR/packages/native"
# Outside this directory: zig prints paths below its working directory as
# relative ones, and scripts/bundle-libcxx.zig accepts only absolute ones.
export ZIG_GLOBAL_CACHE_DIR="${OPENCODE_DIR%/*}/zig-global-cache"
export ZIG_LOCAL_CACHE_DIR="$PWD/.zig-local-cache"

# No download from here on: a proxy that refuses connections makes any attempt fail.
offline() {
  env -u no_proxy -u NO_PROXY http_proxy=http://127.0.0.1:9 https_proxy=http://127.0.0.1:9 \
    all_proxy=http://127.0.0.1:9 "$@"
}

# Upstream's script builds FFmpeg from archives it downloads and checks. Give it
# ours: our FFmpeg version, the zlib Source, and the nasm package. No URL is
# left, so an archive we don't have fails the build instead of being fetched.
ffmpeg_tar="ffmpeg-${MINIMAL_ARG_FFMPEG_VERSION}.tar.xz"
ffmpeg_sha="$(sha256sum "$OPENCODE_DIR/../$ffmpeg_tar" | cut -d' ' -f1)"
sed -i \
  -e "s|^const VERSION = .*|const VERSION = \"${MINIMAL_ARG_FFMPEG_VERSION}\"|" \
  -e "s|^const SHA256 = .*|const SHA256 = \"${ffmpeg_sha}\"|" \
  -e 's|^const \([A-Z]*_*URL\) = .*|const \1 = "file:///add-this-archive-as-a-Source"|' \
  -e '/^  await download(NASM_URL, /d' \
  scripts/build-ffmpeg.ts
for line in "const VERSION = \"${MINIMAL_ARG_FFMPEG_VERSION}\"" "const SHA256 = \"${ffmpeg_sha}\""; do
  grep -qxF "$line" scripts/build-ffmpeg.ts || {
    echo "ERROR: scripts/build-ffmpeg.ts has no line '$line'; update the sed above" >&2
    exit 1
  }
done
urls="$(grep -c 'URL = "file:///add-this-archive-as-a-Source"' scripts/build-ffmpeg.ts || true)"
[ "$urls" = 3 ] || {
  echo "ERROR: scripts/build-ffmpeg.ts has $urls URL constants, not 3; add a Source for each new archive and update the sed above" >&2
  exit 1
}
if grep -q 'https\?://' scripts/build-ffmpeg.ts; then
  echo "ERROR: scripts/build-ffmpeg.ts still names a download" >&2
  exit 1
fi
nasm_dir="$(sed -n 's/^const NASM_VERSION = "\(.*\)"$/nasm-\1/p' scripts/build-ffmpeg.ts)"
[ -n "$nasm_dir" ] || { echo "ERROR: scripts/build-ffmpeg.ts no longer sets NASM_VERSION; update the sed above" >&2; exit 1; }
mkdir -p .cache/ffmpeg/downloads ".cache/ffmpeg/tools/$nasm_dir"
cp "$OPENCODE_DIR/../$ffmpeg_tar" "$OPENCODE_DIR/../zlib-${MINIMAL_ARG_ZLIB_VERSION}.tar.gz" .cache/ffmpeg/downloads/
ln -s "$(command -v nasm)" ".cache/ffmpeg/tools/$nasm_dir/nasm"

# The other Zig and C++ code it uses is vendored in the archive.
offline sh scripts/prepare-zig-deps.sh
offline bun scripts/build-ffmpeg.ts
# Upstream's release build for one target. The target names no CPU, so the code
# is for the baseline one.
offline zig build -Doptimize=ReleaseFast -Drequire-video "-Dlibrary-target=${ZIG_ARCH}-linux-gnu.2.17"
LIBOPENTUI="$PWD/lib/${ZIG_ARCH}-linux/libopentui.so"
objcopy --strip-unneeded "$LIBOPENTUI"

# Put it where the prebuilt one is, after checking that it exports the same.
cd "$OPENCODE_DIR"
prebuilt="$(find node_modules packages/*/node_modules -path "*/@opentui/core-linux-${DIST_ARCH}/libopentui.so" -type f)"
[ -n "$prebuilt" ] || { echo "ERROR: no prebuilt libopentui.so to replace" >&2; exit 1; }
exports() { nm -D --defined-only "$1" | awk '{print $3}' | grep '^ot_\|^getBuildOptions$' | sort; }
exports "$LIBOPENTUI" > exports.ours
[ -s exports.ours ] || { echo "ERROR: our libopentui.so exports no ot_* function" >&2; exit 1; }
for f in $prebuilt; do
  exports "$f" | diff - exports.ours
  # A new file: bun may have hard-linked this one from its cache.
  rm "$f"
  cp "$LIBOPENTUI" "$f"
done

# Draw text and the first frame of an H.264 clip with it.
cat > packages/cli/opentui-check.ts <<'EOF'
import { TextRenderable, VideoRenderable } from "@opentui/core"
import { createTestRenderer } from "@opentui/core/testing"

const { renderer, renderOnce, captureCharFrame } = await createTestRenderer({ width: 20, height: 8 })
renderer.root.add(new TextRenderable(renderer, { content: "built from source" }))
await renderOnce()
const text = captureCharFrame()
if (!text.includes("built from source")) throw new Error(`no text drawn: ${JSON.stringify(text)}`)
const video = new VideoRenderable(renderer, { source: process.argv[2], width: 20, height: 6 })
renderer.root.add(video)
await renderOnce()
const frame = captureCharFrame().replace("built from source", "")
if (!video.ready || !frame.trim()) throw new Error(`no video frame drawn: ${JSON.stringify(frame)}`)
renderer.destroy()
console.log("opentui-check: ok")
EOF
bun packages/cli/opentui-check.ts \
  "$OPENTUI_DIR/packages/core/src/tests/fixtures/video/testsrc-160x90-24fps-2s-video-only.mp4" | tee opentui-check.log
grep -qx 'opentui-check: ok' opentui-check.log
rm packages/cli/opentui-check.ts
# -------------------------------------------------------------------------------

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
# --skip-ripgrep: don't embed a prebuilt rg. opencode looks for rg on PATH first,
# and the ripgrep package is a runtime dependency.
cd packages/cli
bun --bun ./script/build.ts --single --skip-install --skip-web-ui --skip-ripgrep

# The executable must hold our library, byte for byte.
bun -e '
const [exe, lib] = await Promise.all(process.argv.slice(1).map(async (f) => Buffer.from(await Bun.file(f).arrayBuffer())))
if (!exe.includes(lib)) { console.error("ERROR: opencode does not embed the libopentui.so built here"); process.exit(1) }
' "dist/cli-linux-${DIST_ARCH}/bin/opencode" "$LIBOPENTUI"

mkdir -p "$OUTPUT_DIR/usr/bin"
install -m 755 "dist/cli-linux-${DIST_ARCH}/bin/opencode" "$OUTPUT_DIR/usr/bin/opencode"

# Notices for what is linked into libopentui.so, as upstream's npm package has them.
LICENSES="$OUTPUT_DIR/usr/share/licenses/opencode-cli"
mkdir -p "$LICENSES"
install -m 644 "$OPENCODE_DIR/LICENSE" "$LICENSES/LICENSE"
cd "$OPENTUI_DIR"
install -m 644 LICENSE "$LICENSES/LICENSE-OPENTUI"
install -m 644 packages/core/THIRD_PARTY_LICENSES/GHOSTTY "$LICENSES/LICENSE-GHOSTTY"
cd packages/native
for n in YOGA ZIG LLVM; do
  install -m 644 "THIRD_PARTY_LICENSES/$n" "$LICENSES/LICENSE-$n"
done
cd src/vendor
install -m 644 wuffs/LICENSE "$LICENSES/LICENSE-WUFFS"
install -m 644 stb/LICENSE "$LICENSES/LICENSE-STB"
install -m 644 lcms2/LICENSE "$LICENSES/LICENSE-LCMS2"
install -m 644 libwebp/COPYING "$LICENSES/LICENSE-LIBWEBP"
install -m 644 libwebp/PATENTS "$LICENSES/PATENTS-LIBWEBP"
install -m 644 ffmpeg/COPYING.LGPLv2.1 "$LICENSES/LICENSE-FFMPEG"
install -m 644 ffmpeg/LICENSE-ZLIB "$LICENSES/LICENSE-ZLIB"
cat > "$LICENSES/FFMPEG-SOURCE.txt" <<EOF
libopentui.so contains FFmpeg ${MINIMAL_ARG_FFMPEG_VERSION}, unmodified, under LGPL-2.1-or-later:
https://ffmpeg.org/releases/${ffmpeg_tar}
sha256 ${ffmpeg_sha}
The build recipe is packages/opencode-cli in https://github.com/gominimal/pkgs.
EOF
