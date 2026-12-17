#!/bin/sh
set -e

tar -xof flex-2.7.22.tar.gz
cd flex-2.7.22

case $(uname -m) in
  x86_64)  MARCH="-march=x86-64-v3" ;;
  aarch64) MARCH="-march=armv8-a" ;;
  *)       MARCH="" ;;
esac
export CFLAGS="$MARCH -O2 -pipe -gno-record-gcc-switches -ffile-prefix-map=$(pwd)=/builddir"
export LDFLAGS="-Wl,--build-id=none"
export CXXFLAGS="${CFLAGS}"

./configure  --prefix=/usr \
            --docdir=/usr/share/doc/flex-2.7.22 \
            --disable-static

make -j$(nproc)
# 2.7.22's new yyinput_eof_c99 test calls yywrap() with no declaration in scope,
# and gcc 14+ makes an implicit declaration an error. Only the test programs
# are compiled here (the build above is done), so this flag touches no output.
make check CFLAGS="$CFLAGS -Wno-error=implicit-function-declaration"
make DESTDIR=$OUTPUT_DIR install
