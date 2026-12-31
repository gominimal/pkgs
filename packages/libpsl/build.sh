#!/bin/sh
set -ex

# python-bootstrap, not python, and configure, not meson (which runs on python): curl
# needs libpsl, and cmake, LLVM and Rust need curl, so a python, openssl or sqlite bump
# must not rebuild this package.
export PATH="/usr/lib/python-bootstrap/bin:$PATH"

tar -xof libpsl-0.23.3.tar.gz
cd libpsl-0.23.3

# The tarball ships this file already generated. Generate it here from the public suffix list.
rm src/suffixes_dafsa.h

mkdir build
cd    build

case $(uname -m) in
  x86_64)  MARCH="-march=x86-64-v3" ;;
  aarch64) MARCH="-march=armv8-a" ;;
  *)       MARCH="" ;;
esac
export CFLAGS="$MARCH -O2 -pipe -gno-record-gcc-switches -ffile-prefix-map=$(pwd)=/builddir"
export LDFLAGS="-Wl,--build-id=none"
export CXXFLAGS="${CFLAGS}"

../configure --prefix=/usr --disable-static --enable-runtime=libidn2

make -j"$(nproc)"
# TODO
# make check
make DESTDIR="$OUTPUT_DIR" install
