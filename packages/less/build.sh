#!/bin/sh
set -ex

tar -xof "less-$MINIMAL_ARG_VERSION.tar.gz"
cd "less-$MINIMAL_ARG_VERSION"
patch -Np1 -i ../CVE-2026-145754.patch
patch -Np1 -F0 -i ../CVE-2026-158802.patch

case $(uname -m) in
  x86_64)  MARCH="-march=x86-64-v3" ;;
  aarch64) MARCH="-march=armv8-a" ;;
  *)       MARCH="" ;;
esac
export CFLAGS="$MARCH -O2 -pipe -gno-record-gcc-switches -ffile-prefix-map=$(pwd)=/builddir"
export LDFLAGS="-Wl,--build-id=none"
export CXXFLAGS="${CFLAGS}"

./configure --prefix=/usr --sysconfdir=/etc

make -j$(nproc)
make DESTDIR="$OUTPUT_DIR" install
