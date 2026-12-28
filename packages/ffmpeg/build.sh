#!/bin/sh
set -ex

case $(uname -m) in
  x86_64)  MARCH="-march=x86-64-v3" ;;
  aarch64) MARCH="-march=armv8-a" ;;
  *)       MARCH="" ;;
esac
export CFLAGS="$MARCH -O2 -pipe -gno-record-gcc-switches -ffile-prefix-map=$(pwd)=/builddir"
export LDFLAGS="-Wl,--build-id=none"
export CXXFLAGS="${CFLAGS}"

# Backported security fixes; see build.ncl.
patch -Np1 -F0 -i cve-2026-filters.patch

# Fix SVT-AV1 4.x compatibility: enable_adaptive_quantization was removed
sed -i '/enable_adaptive_quantization/d' libavcodec/libsvtav1.c

./configure --prefix=/usr           \
            --disable-static        \
            --enable-shared         \
            --enable-gpl            \
            --enable-version3      \
            --enable-openssl        \
            --enable-libfreetype    \
            --enable-libfontconfig  \
            --enable-libharfbuzz    \
            --enable-libfribidi     \
            --enable-libass         \
            --enable-libdav1d       \
            --enable-libaom         \
            --enable-libopus        \
            --enable-libvmaf        \
            --enable-libvpx         \
            --enable-libsvtav1      \
            --enable-libx264        \
            --enable-libx265        \
            --disable-doc           \
            --disable-debug         \
            --disable-x86asm

# Fail closed if the build would not be redistributable. configure writes the
# license it derived from the flags into config.h; "nonfree and
# unredistributable" (libfdk-aac) must never ship again (pkgs#1110).
echo "ffmpeg license: $(sed -n 's/^#define FFMPEG_LICENSE "\(.*\)"$/\1/p' config.h)"
grep -q '^#define FFMPEG_LICENSE "GPL version 3 or later"$' config.h || {
  echo "ffmpeg: configure did not report GPL version 3 or later; refusing to build" >&2
  exit 1
}

# These parts have open CVEs that the patch above does not fix, because this
# build leaves them out. If one gets enabled, add its fix first.
#   LADSPA 151022; OpenCL 156392, 156394, 156396, 156398; Vulkan 156395;
#   CUDA 156393, 156397, 156399 to 156401; lensfun 156408; x86 asm 156409;
#   whisper 156417, 156418 (all CVE-2026-)
for off in CONFIG_LADSPA CONFIG_OPENCL CONFIG_VULKAN CONFIG_FFNVCODEC \
  CONFIG_LIBLENSFUN CONFIG_WHISPER HAVE_X86ASM; do
  grep -q "^#define $off 0$" config.h || {
    echo "ffmpeg: $off is not disabled; its CVE fixes are not carried" >&2
    exit 1
  }
done

make -j$(nproc)
make DESTDIR=$OUTPUT_DIR install

# Regression checks for the backported fixes that report an error: each graph
# must work with sane values and be refused with the hostile one.
graph() {
  LD_LIBRARY_PATH="$OUTPUT_DIR/usr/lib" timeout 60 "$OUTPUT_DIR/usr/bin/ffmpeg" \
    -hide_banner -nostdin -filter_complex "$1" -frames:v 2 -f null -
}
refused() { # expected message, graph
  if out=$(graph "$2" 2>&1); then
    echo "ffmpeg: accepted a graph it must refuse: $2" >&2
    exit 1
  fi
  case "$out" in
    *"$1"*) echo "refused as expected: $1" ;;
    *) echo "ffmpeg: wrong failure for $2: $out" >&2; exit 1 ;;
  esac
}
# CVE-2026-151041
graph "testsrc2=s=64x64,dctdnoiz=n=4"
refused "is smaller than the block size" "testsrc2=s=8x64,dctdnoiz=n=4"
# CVE-2026-151026
mcompand="sine=d=1,mcompand=args='0.005,0.1 6 -47/-40,-34/-34,-17/-33 22000"
graph "$mcompand 0.1'"
refused "invalid delay" "$mcompand 1e9'"
# CVE-2026-156402
graph "avsynctest=fr=25:d=1[a][v];[a]anullsink;[v]null"
refused "is too low for the sample rate" "avsynctest=fr=1/100000:d=1[a][v];[a]anullsink;[v]null"
# CVE-2026-156415
paletteuse="format=rgba[p];testsrc2=s=64x64:d=1[v];[v][p]paletteuse"
graph "color=c=red:s=16x16:d=1,$paletteuse"
refused "The palette has no opaque color" "color=c=black@0:s=16x16:d=1,$paletteuse"
