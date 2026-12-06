#!/bin/sh
# Bitwuzla, offline: its Meson wraps get their pinned archives from build.ncl
# instead of the network (--wrap-mode=nodownload makes a missing one fail).
set -eu
CADICAL="$MINIMAL_ARG_CADICAL"
SYMFPU="$MINIMAL_ARG_SYMFPU"
MIMALLOC="$MINIMAL_ARG_MIMALLOC"
SRCROOT=$(pwd)

# The wraps must still name what build.ncl pins: a bump that moves one fails
# here instead of building against the wrong source.
grep -qx "directory = cadical-rel-$CADICAL" subprojects/cadical.wrap
grep -qx "source_hash = 0a8ea563b5a25f5aa064634814edab45cc0e45111ea0f5d412a565f806fd7e11" subprojects/cadical.wrap
grep -qx "revision = 40bdec00e99f8ea1b96c3dac0a05eed11c541639" subprojects/symfpu.wrap
grep -qx "directory = mimalloc-$MIMALLOC" subprojects/mimalloc.wrap
grep -qx "source_hash = 5cf9d2a10fae5551b764e888a623da411c6c6beb0221b847f83492ab1932bdab" subprojects/mimalloc.wrap

# wrap-file subprojects: meson takes the archive from packagecache/ under the
# wrap's source_filename, checks its source_hash, unpacks it and applies the
# wrap's patch_directory and diff_files, as it would after a download.
mkdir -p subprojects/packagecache
cp "rel-$CADICAL.tar.gz" "subprojects/packagecache/cadical-$CADICAL.tar.gz"
cp "v$MIMALLOC.tar.gz" "subprojects/packagecache/mimalloc-$MIMALLOC.tar.gz"

# symfpu.wrap is a wrap-git, which nodownload can't clone. Do by hand what
# meson does after the clone: unpack into subprojects/symfpu (the path
# bitwuzla's meson.build reads), overlay patch_directory, apply diff_files.
mkdir subprojects/symfpu
tar -xof "symfpu-$SYMFPU-dual-license.tar.gz" -C subprojects/symfpu --strip-components=1
cp -R subprojects/packagefiles/symfpu/. subprojects/symfpu/
for p in $(sed -n '/^diff_files/,/^$/p' subprojects/symfpu.wrap | sed 's/^diff_files *=//; s/,/ /g'); do
  patch -d subprojects/symfpu -Np1 -F0 < "subprojects/packagefiles/$p"
done
grep -q 'makeOne(' subprojects/symfpu/core/unpackedFloat.h
grep -q 'significandWidthBits' subprojects/symfpu/core/unpackedFloat.h

export CFLAGS="-O2 -ffile-prefix-map=$SRCROOT=/builddir -gno-record-gcc-switches"
export CXXFLAGS="$CFLAGS"
export LDFLAGS="-Wl,--build-id=none"
export ARFLAGS=Drc

# Shared libbitwuzla, so GMP and MPFR link dynamically and stay visible as
# runtime deps (a static build would copy libgmp.a in). The wrap libraries are
# static_library()s either way and end up inside libbitwuzla.
# Release, mimalloc and CaDiCaL as upstream's release binaries; no Python,
# docs or tests.
meson setup build \
  --prefix=/usr --libdir=lib \
  --buildtype=release \
  --wrap-mode=nodownload \
  -Ddefault_library=shared \
  -Dcadical=true \
  -Dmimalloc=enabled \
  -Dpython=false -Ddocs=false -Dtesting=disabled -Dunit_testing=disabled
# The bundled, patched copies must be the ones in use (a system CaDiCaL
# disables features; see build.ncl).
log=build/meson-logs/meson-log.txt
grep -qF "Dependency cadical for host machine from subproject subprojects/cadical-rel-$CADICAL found: YES" "$log"
grep -qF "Dependency symfpu for host machine from subproject subprojects/symfpu found: YES" "$log"
grep -qF "Dependency mimalloc-static for host machine from subproject subprojects/mimalloc-$MIMALLOC found: YES" "$log"
if grep -q "Using a system-wide CaDiCaL" "$log"; then exit 1; fi
ninja -C build -j"$(nproc)"
DESTDIR="$OUTPUT_DIR" meson install -C build --no-rebuild
# The wraps' own installs (static libs, headers) aren't part of this package.
rm -rf "$OUTPUT_DIR/usr/lib/"*.a "$OUTPUT_DIR/usr/include/cadical" "$OUTPUT_DIR/usr/include/mimalloc"* \
  "$OUTPUT_DIR/usr/lib/cmake" "$OUTPUT_DIR/usr/lib/pkgconfig/mimalloc"* "$OUTPUT_DIR/usr/share"
find "$OUTPUT_DIR" | sort
