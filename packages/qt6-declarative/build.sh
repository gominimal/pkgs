#!/bin/sh
set -e

case $(uname -m) in
  x86_64)  MARCH="-march=x86-64-v3" ;;
  aarch64) MARCH="-march=armv8-a" ;;
  *)       MARCH="" ;;
esac
export CFLAGS="$MARCH -O2 -pipe -gno-record-gcc-switches -ffile-prefix-map=$(pwd)=/builddir"
export CXXFLAGS="${CFLAGS}"
export LDFLAGS="-Wl,--build-id=none"

# Install directories come from the Qt6 CMake package qt6-base installed.
cmake -B build -G Ninja \
  -DCMAKE_BUILD_TYPE=Release \
  -DCMAKE_INSTALL_PREFIX=/usr \
  -DQT_BUILD_EXAMPLES=OFF \
  -DQT_BUILD_TESTS=OFF \
  -DQT_GENERATE_SBOM=OFF \
  -DBUILD_WITH_PCH=OFF \
  -DCMAKE_MESSAGE_LOG_LEVEL=STATUS

cmake --build build
DESTDIR="$OUTPUT_DIR" cmake --install build

# Fail the build, not a consumer, if what Quick Controls apps
# import did not get built (each is feature-gated in upstream's CMake).
for m in QtQuick/Controls/Basic QtQuick/Layouts QtQuick/Window Qt/labs/settings; do
  test -f "$OUTPUT_DIR/usr/lib/qt6/qml/$m/qmldir"
done
test -x "$OUTPUT_DIR/usr/bin/qml6"
