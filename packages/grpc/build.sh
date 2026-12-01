#!/bin/bash
set -euo pipefail


# The grpc-proto submodule (see build.ncl): the tag archive ships it empty.
mkdir -p third_party/grpc-proto
tar -xof dd549fc4ed04b60b0fdd3866b82ef0a7c87c6e4f.tar.gz -C third_party/grpc-proto --strip-components=1
test -f third_party/grpc-proto/grpc/reflection/v1/reflection.proto

# OpenSSL 4 returns `const X509_NAME*` from X509_get_subject_name. grpc 1.86's
# X509SubjectRfc2253 (grpc/grpc#43425) stores it in a non-const pointer, which
# g++ rejects (FTBFS). X509_NAME_print_ex takes a const name on OpenSSL 3 and 4
# and BoringSSL, so const is right everywhere. Still unfixed on grpc master
# (2026-11-30). The grep fails the build once upstream changes the line.
f=src/core/tsi/ssl_transport_security_utils.cc
sed -i 's/^  X509_NAME\* subject_name = X509_get_subject_name(cert);$/  const X509_NAME* subject_name = X509_get_subject_name(cert);/' "$f"
grep -q '^  const X509_NAME\* subject_name = X509_get_subject_name(cert);$' "$f"

export CFLAGS="-O3 -pipe -ffile-prefix-map=$(pwd)=/builddir -gno-record-gcc-switches"
export CXXFLAGS="$CFLAGS"
export LDFLAGS="-Wl,--build-id=none"
export ARFLAGS=Drc

cmake -B build \
  -DCMAKE_INSTALL_PREFIX=/usr \
  -DCMAKE_INSTALL_LIBDIR=/usr/lib \
  -DCMAKE_BUILD_TYPE=Release \
  -DBUILD_SHARED_LIBS=ON \
  -DgRPC_INSTALL=ON \
  -DgRPC_BUILD_TESTS=OFF \
  -DgRPC_ABSL_PROVIDER=package \
  -DgRPC_CARES_PROVIDER=package \
  -DgRPC_PROTOBUF_PROVIDER=package \
  -DgRPC_RE2_PROVIDER=package \
  -DgRPC_SSL_PROVIDER=package \
  -DgRPC_ZLIB_PROVIDER=package \
  -DgRPC_DOWNLOAD_ARCHIVES=OFF \
  -DCMAKE_CXX_STANDARD=14
make -C build -j$(nproc)
make DESTDIR=$OUTPUT_DIR -C build install

# Do not embed a trust store (AGENTS.md). grpc installs its own root bundle as
# usr/share/grpc/roots.pem, a private copy that never gets our ca-certificates
# distrust list (CVE-2026-111943: emSign ECC Root CA - G3 and AAA Certificate
# Services, packages/ca-certificates/distrust.txt). grpc 1.85's C core reads the
# OS trust store before it (DefaultSslRootStore::ComputePemRootCerts in
# src/core/credentials/transport/tls/ssl_utils.cc: config path, language
# override, then LoadSystemRootCerts, whose first Linux path is
# /etc/ssl/certs/ca-certificates.crt, and only then roots.pem). So the bundle
# matters only where there is no system store, and there it would silently
# trust a stale list. It is not shipped; ca-certificates is a runtime dep, so
# the system store is always present.
rm -f "$OUTPUT_DIR/usr/share/grpc/roots.pem"
rmdir "$OUTPUT_DIR/usr/share/grpc" 2>/dev/null || true
