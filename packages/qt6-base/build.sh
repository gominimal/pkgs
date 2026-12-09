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

# Features are set explicitly rather than auto-detected, so a dependency that
# goes missing fails configure instead of silently dropping a feature.
#   xcb / eglfs / vulkan / cups / gtk3 / libudev: their libraries aren't
#     packaged (or, for eglfs, mesa's libEGL would clash with libglvnd's).
#   dbus_linked off: Qt finds libdbus only through its CMake package, which
#     the dbus package doesn't ship. QtDBus then loads libdbus-1.so.3 at
#     run time instead (dbus stays a runtime dep for that).
#   PCH off and SBOM off: both embed build-specific data.
cmake -B build -G Ninja \
  -DCMAKE_BUILD_TYPE=Release \
  -DCMAKE_INSTALL_PREFIX=/usr \
  -DINSTALL_BINDIR=lib/qt6/bin \
  -DINSTALL_PUBLICBINDIR=bin \
  -DINSTALL_LIBEXECDIR=lib/qt6/libexec \
  -DINSTALL_ARCHDATADIR=lib/qt6 \
  -DINSTALL_DATADIR=share/qt6 \
  -DINSTALL_DOCDIR=share/doc/qt6 \
  -DINSTALL_EXAMPLESDIR=share/doc/qt6/examples \
  -DINSTALL_INCLUDEDIR=include/qt6 \
  -DINSTALL_MKSPECSDIR=lib/qt6/mkspecs \
  -DQT_BUILD_EXAMPLES=OFF \
  -DQT_BUILD_TESTS=OFF \
  -DQT_GENERATE_SBOM=OFF \
  -DBUILD_WITH_PCH=OFF \
  -DCMAKE_MESSAGE_LOG_LEVEL=STATUS \
  -DINPUT_opengl=desktop \
  -DFEATURE_egl=ON \
  -DFEATURE_eglfs=OFF \
  -DFEATURE_xcb=OFF \
  -DFEATURE_xlib=OFF \
  -DFEATURE_vulkan=OFF \
  -DFEATURE_xkbcommon=ON \
  -DFEATURE_fontconfig=ON \
  -DFEATURE_system_freetype=ON \
  -DFEATURE_system_harfbuzz=ON \
  -DFEATURE_system_jpeg=ON \
  -DFEATURE_system_png=ON \
  -DFEATURE_system_pcre2=ON \
  -DFEATURE_system_zlib=ON \
  -DFEATURE_system_sqlite=ON \
  -DFEATURE_sql_sqlite=ON \
  -DFEATURE_sql_psql=OFF \
  -DFEATURE_sql_mysql=OFF \
  -DFEATURE_sql_odbc=OFF \
  -DFEATURE_icu=ON \
  -DFEATURE_glib=ON \
  -DFEATURE_zstd=ON \
  -DFEATURE_brotli=ON \
  -DFEATURE_openssl_linked=ON \
  -DFEATURE_dbus_linked=OFF \
  -DFEATURE_cups=OFF \
  -DFEATURE_gtk3=OFF \
  -DFEATURE_libudev=OFF \
  -DFEATURE_libproxy=OFF \
  -DFEATURE_journald=OFF \
  -DFEATURE_syslog=OFF

cmake --build build
DESTDIR="$OUTPUT_DIR" cmake --install build

# INSTALL_PUBLICBINDIR makes the install step link the user-facing tools into
# usr/bin with a `6` suffix (qmake6, qtpaths6, ...), as relative symlinks.
test -x "$OUTPUT_DIR/usr/bin/qmake6"

# build.ncl lists the libexec files by name; fail here if upstream's set changes,
# rather than silently shipping a Qt without one of them.
expected="cmake_automoc_parser moc qlalr qt-android-runner.py qt-cmake-private qt-cmake-private-install.cmake qt-cmake-standalone-test qt-internal-configure-examples qt-internal-configure-tests qt_cyclonedx_generator.py qvkgen rcc syncqt tracegen tracepointgen uic"
actual=$(ls "$OUTPUT_DIR/usr/lib/qt6/libexec" | LC_ALL=C sort | tr '\n' ' ')
actual=${actual% }
if [ "$actual" != "$expected" ]; then
  echo "libexec contents changed; update the libexec outputs in build.ncl:" >&2
  echo "  expected: $expected" >&2
  echo "  actual:   $actual" >&2
  exit 1
fi
