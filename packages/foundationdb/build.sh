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

# The build has no network. FDB's CMake fetches its third-party code at build
# time unless it finds it installed; every fetch is either served from a package
# (boost, msgpack-cxx, openssl), from a Source pinned in build.ncl (fmt, toml11,
# doctest), or switched off (RocksDB, gRPC, Swift, AWS, jemalloc, benchmarks).
# A fetch that slips through fails the build instead of reaching the network.
here=$(pwd)
# extract = false Sources land under their URL's file name; each archive's top
# directory is <name>-<version>/.
mkdir -p deps
for t in 11.1.4 v3.8.1; do
  tar -xof "$t.tar.gz" -C deps
done
test -f deps/fmt-11.1.4/CMakeLists.txt
test -f deps/toml11-3.8.1/toml.hpp

# OpenSSL 4. FDB 8.0 breaks against it in two files (const X509 accessors):
# foundationdb-8.0.1-openssl4.patch (MkCert builds the subject X509_NAME
# separately; TLSConfig gains `const` only). Upstream has no fix
# (apple/foundationdb#14348 pins 3.5 instead); drop the patch when it does.
# Both hashes are checked, so a different upstream file fails here instead of
# being patched wrongly, and a partial apply cannot pass.
echo "9bf3d73ce35cf42ff0185b9c418206bc093e6caec7b00086111486ef346f5939  flow/MkCert.cpp" | sha256sum -c -
echo "c8e942c8ece3987a9f20acb930300d38ea1cae998e944bfaed078c1908cd5e2b  flow/TLSConfig.cpp" | sha256sum -c -
patch -Np1 -F0 -i ./foundationdb-8.0.1-openssl4.patch
echo "c22fc42758abe2604c12bd6b4016f49d9479783e2f9477e6a0ecd0639f861a52  flow/MkCert.cpp" | sha256sum -c -
echo "a48ee43c267b180eaf535b5d8398cf34148e2dc6037343d189c24da4f97c1d35  flow/TLSConfig.cpp" | sha256sum -c -

# Use shared OpenSSL (static libs not available in this environment)
sed -i 's/set(OPENSSL_USE_STATIC_LIBS TRUE)/set(OPENSSL_USE_STATIC_LIBS FALSE)/' cmake/FDBComponents.cmake

# Boost: ours (shared), not the 1.89 FDB would otherwise download and build.
# FDB asks for exactly 1.89.0 and static libs; take any Boost (ours is newer,
# with the same asio API) and require it, so a miss fails instead of falling
# back to the download.
sed -i 's/^set(Boost_USE_STATIC_LIBS ON)$/set(Boost_USE_STATIC_LIBS OFF)/' cmake/CompileBoost.cmake
sed -i 's/^find_package(Boost 1\.89\.0 EXACT QUIET$/find_package(Boost REQUIRED/' cmake/CompileBoost.cmake

# msgpack: our msgpack-cxx 9 instead of downloading msgpack 3.3.0 (2020). FDB
# asks for msgpack-cxx 6, and msgpack-cxx's version file only accepts the same
# major, so ask for 9 and require it.
sed -i 's/^find_package(msgpack-cxx 6 QUIET CONFIG)$/find_package(msgpack-cxx 9 REQUIRED CONFIG)/' cmake/GetMsgpack.cmake

# doctest (C binding unit tests): a git clone at build time. Point it at the
# pinned archive; ExternalProject still checks the hash.
sed -i \
  -e "s|GIT_REPOSITORY https://github.com/onqtam/doctest.git|URL file://$here/v2.4.8.tar.gz|" \
  -e "s|GIT_TAG 7b9885133108ae301ddd16e2651320f54cafeba7 # v2.4.8|URL_HASH SHA256=f52763630aa17bd9772b54e14b6cdd632c87adf0169455a86a49bd94abf2cd83|" \
  bindings/c/test/unit/third_party/CMakeLists.txt

# Microbenchmarks: EXCLUDE_FROM_ALL, but configuring them still git-clones
# googlebenchmark. Not shipped; don't configure them.
sed -i '/add_subdirectory(bench EXCLUDE_FROM_ALL)/s/^/#/' flow/CMakeLists.txt fdbrpc/CMakeLists.txt fdbclient/CMakeLists.txt
sed -i '/add_subdirectory(bench\/coroflow EXCLUDE_FROM_ALL)/s/^/#/' fdbserver/CMakeLists.txt

# Disable the binding tester. bindings/CMakeLists.txt guards it with only
# `if(NOT WIN32 AND NOT OPEN_FOR_IDE)`, so on Linux it runs unconditionally --
# it ignores every WITH_*_BINDING flag AND BUILD_TESTING=OFF. Its
# prepare_binding_test_files step then fails copying /build/bindings.
sed -i '/package_bindingtester/s/^/#/' bindings/CMakeLists.txt

# C++20 forbids naming a constructor with a template-id (`Promise<T>(...)`
# inside `class Promise`); gcc 16 rejects it (-Wtemplate-id-cdtor, found by
# the gcc 16.2 world-build canary, gominimal/pkgmgr-rs#1182). Upstream still
# has all four in 8.0.1. The plain name means the same thing in every standard,
# so this is a no-op for gcc 15.
sed -i 's/explicit Promise<T>(SAV<T>\* ptr)/explicit Promise(SAV<T>* ptr)/' flow/include/flow/flow.h
sed -i 's/explicit ReplyPromise<T>(SAV<T>\* ptr)/explicit ReplyPromise(SAV<T>* ptr)/' fdbrpc/include/fdbrpc/fdbrpc.h
sed -i 's/explicit IteratorImpl<isConst>(/explicit IteratorImpl(/' fdbrpc/include/fdbrpc/RangeMap.h flow/include/flow/IndexedSet.h

# sed -i is silent on a miss: check every rewrite above took, so an upstream
# change fails here instead of quietly re-enabling a download or a fix.
fail() { echo "foundationdb: $1" >&2; exit 1; }
grep -q '^set(Boost_USE_STATIC_LIBS OFF)$' cmake/CompileBoost.cmake || fail "Boost static-libs rewrite missed"
grep -q '^find_package(Boost REQUIRED$' cmake/CompileBoost.cmake || fail "Boost find_package rewrite missed"
grep -q 'find_package(msgpack-cxx 9 REQUIRED CONFIG)' cmake/GetMsgpack.cmake || fail "msgpack-cxx rewrite missed"
grep -q "URL file://$here/v2.4.8.tar.gz" bindings/c/test/unit/third_party/CMakeLists.txt || fail "doctest URL rewrite missed"
grep -q 'URL_HASH SHA256=f52763630aa17bd9772b54e14b6cdd632c87adf0169455a86a49bd94abf2cd83' bindings/c/test/unit/third_party/CMakeLists.txt || fail "doctest hash rewrite missed"
if grep -n 'GIT_REPOSITORY' bindings/c/test/unit/third_party/CMakeLists.txt; then fail "doctest still cloned over the network"; fi
if grep -nE '^[[:space:]]*add_subdirectory\(bench' flow/CMakeLists.txt fdbrpc/CMakeLists.txt fdbclient/CMakeLists.txt fdbserver/CMakeLists.txt; then
  fail "a benchmark directory (googlebenchmark clone) is still configured"
fi
if grep -nE '^[[:space:]]*package_bindingtester' bindings/CMakeLists.txt; then fail "binding tester still enabled"; fi
if grep -nE 'explicit (Promise<T>|ReplyPromise<T>|IteratorImpl<isConst>)\(' \
  flow/include/flow/flow.h fdbrpc/include/fdbrpc/fdbrpc.h \
  fdbrpc/include/fdbrpc/RangeMap.h flow/include/flow/IndexedSet.h; then
  fail "template-id constructor fix did not apply"
fi

# FETCHCONTENT_FULLY_DISCONNECTED: FetchContent never downloads; fmt and toml11
# come from the pinned sources, and any other FetchContent fails configure.
cmake -B build -G Ninja \
  -DCMAKE_INSTALL_PREFIX=/usr \
  -DCMAKE_BUILD_TYPE=Release \
  -DFETCHCONTENT_FULLY_DISCONNECTED=ON \
  -DFETCHCONTENT_SOURCE_DIR_FMT="$here/deps/fmt-11.1.4" \
  -DFETCHCONTENT_SOURCE_DIR_TOML11="$here/deps/toml11-3.8.1" \
  -DBUILD_DOCUMENTATION=OFF \
  -DBUILD_PYTHON_BINDING=OFF \
  -DBUILD_JAVA_BINDING=OFF \
  -DBUILD_GO_BINDING=OFF \
  -DBUILD_RUBY_BINDING=OFF \
  -DBUILD_SWIFT_BINDING=OFF \
  -DWITH_ROCKSDB=OFF \
  -DWITH_GRPC=OFF \
  -DBUILD_AWS_BACKUP=OFF \
  -DBUILD_TESTING=OFF \
  -DUSE_JEMALLOC=OFF

# Configure must have taken our Boost and msgpack-cxx, not a fallback.
grep -iE '^(boost|msgpack)[^:]*_DIR:' build/CMakeCache.txt || true
grep -qE '^Boost_DIR:PATH=/usr/lib(64)?/cmake/Boost-' build/CMakeCache.txt || fail "configure did not use the boost package"
grep -qE '^msgpack-cxx_DIR:[A-Z]+=/usr/lib(64)?/cmake/msgpack-cxx' build/CMakeCache.txt || fail "configure did not use the msgpack-cxx package"

# Create stub Python binding files so copy_binding_output_files target succeeds
# (Python bindings are disabled but the binding tester still tries to copy them)
mkdir -p build/bindings/python/fdb
touch build/bindings/python/fdb/fdboptions.py
touch build/bindings/python/fdb/apiversion.py

JOBS=$(( $(nproc) / 4 ))
[ "$JOBS" -lt 1 ] && JOBS=1

ninja -C build -j"$JOBS"
DESTDIR="$OUTPUT_DIR" ninja -C build -j"$JOBS" install

# Move sbin binaries (fdbserver) to bin
mv "$OUTPUT_DIR/usr/sbin/"* "$OUTPUT_DIR/usr/bin/" 2>/dev/null || true
rmdir "$OUTPUT_DIR/usr/sbin" 2>/dev/null || true

# Move fdbmonitor to bin (separate binary)
mv "$OUTPUT_DIR/usr/lib/foundationdb/fdbmonitor" "$OUTPUT_DIR/usr/bin/" 2>/dev/null || true

# Replace duplicate copies of fdbbackup with symlinks (argv[0]-dispatched)
rm -f "$OUTPUT_DIR/usr/lib/foundationdb/backup_agent/backup_agent" 2>/dev/null || true
for name in fdbrestore fdbdr dr_agent backup_agent; do
  rm -f "$OUTPUT_DIR/usr/bin/$name" 2>/dev/null || true
  ln -s fdbbackup "$OUTPUT_DIR/usr/bin/$name"
done
rm -rf "$OUTPUT_DIR/usr/lib/foundationdb" 2>/dev/null || true

# Fail closed: built against OpenSSL 4 (libssl.so.4), never the 3.x compat tree.
test -e "$OUTPUT_DIR/usr/bin/fdbserver"
# fdbserver (which does TLS) must NEED libssl.so.4 as the positive control, and
# nothing we ship may NEED the 3.x libraries. Not every library links OpenSSL:
# libfdb_c_shim.so dlopen()s libfdb_c at run time and links no SSL itself, so
# "links .so.4" is required of fdbserver only.
readelf -d "$OUTPUT_DIR/usr/bin/fdbserver" | grep -q 'NEEDED.*\[libssl\.so\.4\]' || {
  echo "ERROR: fdbserver does not link libssl.so.4 (OpenSSL 4)" >&2; exit 1; }
for f in "$OUTPUT_DIR"/usr/bin/* "$OUTPUT_DIR"/usr/lib/*.so*; do
  [ -L "$f" ] && continue
  [ -f "$f" ] || continue
  readelf -h "$f" >/dev/null 2>&1 || continue
  ! readelf -d "$f" | grep -qE 'NEEDED.*lib(ssl|crypto)\.so\.3' || {
    echo "ERROR: $f links OpenSSL 3 (libssl/libcrypto .so.3)" >&2; exit 1; }
done
