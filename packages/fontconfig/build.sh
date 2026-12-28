#!/bin/sh
set -e

case $(uname -m) in
  x86_64)  MARCH="-march=x86-64-v3" ;;
  aarch64) MARCH="-march=armv8-a" ;;
  *)       MARCH="" ;;
esac
export CFLAGS="$MARCH -O2 -pipe -gno-record-gcc-switches -ffile-prefix-map=$(pwd)=/builddir"
export LDFLAGS="-Wl,--build-id=none"
export CXXFLAGS="${CFLAGS}"

# nodownload: a missing dependency fails here instead of being fetched.
# The tests download fonts, and the cache is built on the user's machine.
meson setup build --prefix=/usr --buildtype=release --wrap-mode=nodownload \
  --sysconfdir=/etc \
  --localstatedir=/var \
  -Dxml-backend=expat \
  -Dcache-build=disabled \
  -Ddoc=disabled \
  -Dtests=disabled
ninja -C build
DESTDIR="$OUTPUT_DIR" ninja -C build install
