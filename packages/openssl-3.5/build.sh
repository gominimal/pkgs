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

# OpenSSL's November 2026 security fixes (advisories of 2026-11-10, 2026-11-17 and
# 2026-11-24, all rated Low), carried as patches because 3.5.10 is announced but not released. Each patch
# is upstream's own commit on the openssl-3.5 branch (the one the advisory links), unchanged
# unless noted, applied in the order it landed on that branch. -F0 refuses fuzzy hunks.
# Every file a patch touches is hashed before and after, so a different tarball fails
# here instead of patching the wrong file, and a partial apply cannot pass.
# Drop this whole block (and the cve-*.patch files) when version >= 3.5.10.

# CVE-2026-95692: out-of-bounds read and wrong IV length handling in AES-GCM-SIV.
# https://github.com/openssl/openssl/commit/257a3427aa0ef8d9dd2ef5b3e2d1c021a221b116
echo "1c9190d4dfbb2fd767c588376167358e7fd32b135aad0827b8d2cd6b78d69793  providers/implementations/ciphers/cipher_aes_gcm_siv.c" | sha256sum -c -
patch -Np1 -F0 -i ./cve-2026-95692.patch
echo "62510edfb867c2c33b034ec7f1f04913551827441a0f156966bc857cc271c211  providers/implementations/ciphers/cipher_aes_gcm_siv.c" | sha256sum -c -

PREFIX=/usr/lib/openssl-3.5

# Same flags as packages/openssl except the prefix. OPENSSLDIR stays /etc/ssl so the CA
# store and openssl.cnf are shared; MODULESDIR / ENGINESDIR follow libdir into $PREFIX/lib.
# OpenSSL's advisories of 2026-11-24 (all rated Low), same rules as above: upstream's commits
# on the openssl-3.5 branch, unchanged, in the order they landed there, after the block above.

# CVE-2026-107494: unbounded QUIC RETIRE_CONNECTION_ID frame sending queue (memory exhaustion); a follow-up to
# the CVE-2026-84784 fix, which 3.5.9 already contains.
# https://github.com/openssl/openssl/commit/734c6cd7444bdbf589bfec917e47598c1b21ddd3
echo "40325390c0dd9fcb8bb859bb9438d403cd7d3f6e399e5fe8bcad6ebfab6e858c  include/internal/quic_channel.h" | sha256sum -c -
echo "25d4c6efcddebbc4cfd180ac86389740e9eaded490e940346f7f8ad0d9faf76b  ssl/quic/quic_channel.c" | sha256sum -c -
echo "6e602eef8fab4cb7119bbb500d5c5aae4f42fecad1584046b2604cbbdb173dea  ssl/quic/quic_channel_local.h" | sha256sum -c -
patch -Np1 -F0 -i ./cve-2026-107494.patch
echo "3baf3cf15d701f818d08207824f2b9750c2976444a1d9d623192547a268fdc22  include/internal/quic_channel.h" | sha256sum -c -
echo "f2d149fc745d3e0862d62ec94517c6558e7c813d0788e7862763d00a114e55a1  ssl/quic/quic_channel.c" | sha256sum -c -
echo "81e651ba367dcaa6c6a8582d66d315d69f9ad89e8221467fcf7bf25bc87b0346  ssl/quic/quic_channel_local.h" | sha256sum -c -

./config --prefix="$PREFIX"     \
         --openssldir=/etc/ssl  \
         --libdir=lib           \
         shared                 \
         zlib-dynamic

make -j$(nproc)
sed -i '/INSTALL_LIBS/s/libcrypto.a libssl.a//' Makefile
# install_sw = install_dev install_engines install_modules install_runtime: libraries,
# headers, pkgconfig, cmake, engines, modules and programs. It does not write OPENSSLDIR
# (that is install_ssldirs) or the docs.
make DESTDIR="$OUTPUT_DIR" install_sw

P="$OUTPUT_DIR$PREFIX"
# The CLI belongs to packages/openssl (/usr/bin/openssl, 4.x). Nothing under bin/ is an
# output; delete it so the tree holds only what the outputs capture.
find "$P/bin" -mindepth 1 -delete
rmdir "$P/bin"
find "$P/lib" -maxdepth 1 -name '*.a' -delete

# Runtime sonames onto the default loader path; the dev tree keeps link-time symlinks.
mkdir -p "$OUTPUT_DIR/usr/lib"
for l in libssl libcrypto; do
  mv "$P/lib/$l.so.3" "$OUTPUT_DIR/usr/lib/$l.so.3"
  ln -sfn "../../$l.so.3" "$P/lib/$l.so"
done

# Fail closed on the layout the outputs and consumers rely on.
test -e "$OUTPUT_DIR/usr/lib/libssl.so.3"
test -e "$OUTPUT_DIR/usr/lib/libcrypto.so.3"
test -e "$P/lib/libssl.so"
test -e "$P/include/openssl/opensslv.h"
test -e "$P/lib/pkgconfig/openssl.pc"
test -e "$P/lib/ossl-modules/legacy.so"
grep -qE '^# *define OPENSSL_VERSION_MINOR +5$' "$P/include/openssl/opensslv.h"
