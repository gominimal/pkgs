#!/bin/sh
set -eu

# Header-only: nothing is compiled, cmake only installs the headers and the
# CMake package. Docs, tests and examples off; no Boost (see build.ncl).
cmake -B build -G Ninja \
  -DCMAKE_INSTALL_PREFIX=/usr \
  -DCMAKE_INSTALL_LIBDIR=lib \
  -DCMAKE_BUILD_TYPE=Release \
  -DMSGPACK_USE_BOOST=OFF \
  -DMSGPACK_BUILD_DOCS=OFF \
  -DMSGPACK_BUILD_TESTS=OFF \
  -DMSGPACK_BUILD_EXAMPLES=OFF
DESTDIR="$OUTPUT_DIR" ninja -C build install

# The exported target must carry MSGPACK_NO_BOOST, or a consumer would need Boost.
grep -q MSGPACK_NO_BOOST "$OUTPUT_DIR/usr/lib/cmake/msgpack-cxx/msgpack-cxx-targets.cmake"
