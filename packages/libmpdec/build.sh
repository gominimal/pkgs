#!/bin/sh
set -e

tar -xof "mpdecimal-${MINIMAL_ARG_VERSION}.tar.gz"
cd "mpdecimal-${MINIMAL_ARG_VERSION}"

case $(uname -m) in
  x86_64)  MARCH="-march=x86-64-v3" ;;
  aarch64) MARCH="-march=armv8-a" ;;
  *)       MARCH="" ;;
esac
# configure puts its own -O2 and warning flags in front of these.
export CC=gcc
export CFLAGS="$MARCH -O2 -pipe -gno-record-gcc-switches -ffile-prefix-map=$(pwd)=/builddir"
export LDFLAGS="-Wl,--build-id=none"

./configure --prefix=/usr       \
            --libdir=/usr/lib   \
            --disable-static    \
            --disable-cxx

make -j"$(nproc)"
# check_local runs the tests shipped in the tarball. Plain `check` downloads the
# official decTest suite, and this build has no network.
make check_local
make DESTDIR="$OUTPUT_DIR" install

readelf -d "$OUTPUT_DIR/usr/lib/libmpdec.so.4" | grep -q 'SONAME.*\[libmpdec\.so\.4\]' || {
  echo "libmpdec: libmpdec.so.4 is missing or its SONAME changed" >&2
  exit 1
}
