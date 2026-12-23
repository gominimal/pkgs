#!/bin/sh
set -eux

case $(uname -m) in
  x86_64)  MARCH="-march=x86-64-v3" ;;
  aarch64) MARCH="-march=armv8-a" ;;
  *)       MARCH="" ;;
esac

# HAProxy bakes OPT_CFLAGS/CPU_CFLAGS/CFLAGS/DEFINE into `haproxy -vv`, so the
# build-dir path remap goes in SILENT_DEFINE, which is passed to the compiler
# but not recorded. ARCH_FLAGS defaults to -g; drop it.
make -j"$(nproc)" \
  CC=gcc \
  TARGET=linux-glibc \
  OPT_CFLAGS="-O3 -pipe" \
  CPU_CFLAGS="$MARCH" \
  ARCH_FLAGS= \
  SILENT_DEFINE="-gno-record-gcc-switches -ffile-prefix-map=$(pwd)=/builddir" \
  LDFLAGS="-Wl,--build-id=none" \
  USE_OPENSSL=1 \
  USE_PCRE2=1 \
  USE_PCRE2_JIT=1 \
  USE_ZLIB=1 \
  USE_LUA=1 \
  LUA_INC=/usr/include/lua5.4 \
  LUA_LIB_NAME=lua5.4 \
  USE_PROMEX=1

mkdir -p "$OUTPUT_DIR/usr/bin"
install -m 755 haproxy "$OUTPUT_DIR/usr/bin/haproxy"
# probe: run the tests
