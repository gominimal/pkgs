#!/bin/bash
# Seeded by `pkgmgr import wolfi qt6-qtbase`. Changes from the seed's opts:
#  - CMAKE_INTERPROCEDURAL_OPTIMIZATION=ON -> OFF (LTO off, per the plan)
#  - INSTALL_PUBLICBINDIR=usr/bin -> bin: relative to the /usr prefix, so the
#    seed would have installed /usr/usr/bin (Wolfi's cmake/configure quirk)
#  - CMAKE_POLICY_VERSION_MINIMUM=3.5 dropped: qtbase needs no policy floor
#  - INSTALL_LIBEXECDIR=lib/qt6/libexec added (Arch's layout; default is libexec)
#  - FEATURE_* below: the decided feature set
set -euo pipefail

case $(uname -m) in
  x86_64)  MARCH="-march=x86-64-v3" ;;
  aarch64) MARCH="-march=armv8-a" ;;
  *)       MARCH="" ;;
esac
export CFLAGS="$MARCH -O2 -pipe -gno-record-gcc-switches -ffile-prefix-map=$(pwd)=/builddir"
export CXXFLAGS="${CFLAGS}"
export LDFLAGS="-Wl,--build-id=none"
export ARFLAGS=Drc

# Layout: Wolfi's/Arch's (qmake, moc & co under lib/qt6, versioned *6 links in
# usr/bin). FEATURE_x=ON makes CMake fail if x's precondition is not met, so a
# missing dependency is a configure error, not a silently smaller Qt.
#
# OpenGL is GLES2 over EGL (mesa): pkgs' mesa is built -Dglx=disabled, so there
# is no libGL / GLX to build desktop GL against. xcb gets the xcb_egl
# integration; offscreen and QtQuick's software backend need no GL at all.
cmake -S . -B build -G Ninja \
  -DCMAKE_BUILD_TYPE=Release \
  -DCMAKE_INSTALL_PREFIX=/usr \
  -DCMAKE_INSTALL_LIBDIR=lib \
  -DCMAKE_INTERPROCEDURAL_OPTIMIZATION=OFF \
  -DINSTALL_BINDIR=lib/qt6/bin \
  -DINSTALL_PUBLICBINDIR=bin \
  -DINSTALL_LIBEXECDIR=lib/qt6/libexec \
  -DINSTALL_DOCDIR=share/doc/qt6 \
  -DINSTALL_ARCHDATADIR=lib/qt6 \
  -DINSTALL_DATADIR=share/qt6 \
  -DINSTALL_INCLUDEDIR=include/qt6 \
  -DINSTALL_MKSPECSDIR=lib/qt6/mkspecs \
  -DINSTALL_EXAMPLESDIR=share/doc/qt6/examples \
  -DQT_BUILD_EXAMPLES=OFF \
  -DQT_BUILD_TESTS=OFF \
  -DQT_GENERATE_SBOM=OFF \
  -DFEATURE_ltcg=OFF \
  -DFEATURE_reduce_relocations=OFF \
  -DFEATURE_journald=OFF \
  -DFEATURE_glib=OFF \
  -DFEATURE_cups=OFF \
  -DFEATURE_vulkan=OFF \
  -DFEATURE_gssapi=OFF \
  -DFEATURE_libproxy=OFF \
  -DFEATURE_brotli=OFF \
  -DFEATURE_eglfs=OFF \
  -DFEATURE_androiddeployqt=OFF \
  -DFEATURE_wasmdeployqt=OFF \
  -DFEATURE_harmonydeployqt=OFF \
  -DFEATURE_xcb_sm=OFF \
  -DFEATURE_libinput=OFF \
  -DFEATURE_mtdev=OFF \
  -DFEATURE_tslib=OFF \
  -DFEATURE_sql_mysql=OFF \
  -DFEATURE_sql_psql=OFF \
  -DFEATURE_sql_odbc=OFF \
  -DFEATURE_sql_ibase=OFF \
  -DFEATURE_sql_oci=OFF \
  -DFEATURE_sql_db2=OFF \
  -DFEATURE_sql_mimer=OFF \
  -DFEATURE_gui=ON \
  -DFEATURE_widgets=ON \
  -DFEATURE_printsupport=ON \
  -DFEATURE_concurrent=ON \
  -DFEATURE_xml=ON \
  -DFEATURE_testlib=ON \
  -DFEATURE_network=ON \
  -DFEATURE_qmake=ON \
  -DINPUT_opengl=es2 \
  -DFEATURE_opengl=ON \
  -DFEATURE_opengles2=ON \
  -DFEATURE_egl=ON \
  -DFEATURE_xcb=ON \
  -DFEATURE_xcb_xlib=ON \
  -DFEATURE_xcb_egl_plugin=ON \
  -DFEATURE_xcb_glx_plugin=OFF \
  -DFEATURE_xkbcommon=ON \
  -DFEATURE_xkbcommon_x11=ON \
  -DFEATURE_openssl=ON \
  -DFEATURE_openssl_linked=ON \
  -DFEATURE_dbus=ON \
  -DFEATURE_dbus_linked=ON \
  -DFEATURE_icu=ON \
  -DFEATURE_fontconfig=ON \
  -DFEATURE_zstd=ON \
  -DFEATURE_sql=ON \
  -DFEATURE_sql_sqlite=ON \
  -DFEATURE_system_sqlite=ON \
  -DFEATURE_system_zlib=ON \
  -DFEATURE_system_pcre2=ON \
  -DFEATURE_system_freetype=ON \
  -DFEATURE_system_harfbuzz=ON \
  -DFEATURE_system_png=ON \
  -DFEATURE_system_jpeg=ON \
  -DFEATURE_system_doubleconversion=OFF \
  -DFEATURE_system_libb2=OFF \
  -DFEATURE_system_textmarkdownreader=OFF

cat build/config.summary || true

ninja -C build
DESTDIR="$OUTPUT_DIR" ninja -C build install

# What landed, and what it links: the built tree stays on the build server, so
# the --verbose log is where outputs and runtime_deps are checked against it.
# (One line per section: the build log drops lines from long bursts.)
cd "$OUTPUT_DIR"
echo "=== qt6-base: dirs: $(find . -mindepth 1 \( -type f -o -type l \) | grep -vE '^\./usr/(include/qt6|lib/qt6/mkspecs|lib/cmake|share/qt6/wayland)/' | sed -E 's|/[^/]*$||' | sort | uniq -c | awk '{printf "%s:%s ", $2, $1}')"
echo "=== qt6-base: bins: $(ls usr/bin usr/lib/qt6/bin usr/lib/qt6/libexec 2>&1 | tr '\n' ' ')"
echo "=== qt6-base: plugins: $(find usr/lib/qt6/plugins | tr '\n' ' ')"
echo "=== qt6-base: NEEDED: $(find . -type f \( -name '*.so*' -o -perm -u+x \) -print0 |
  xargs -0 readelf -d 2>/dev/null | sed -n 's/.*Shared library: \[\(.*\)\]/\1/p' | sort -u | tr '\n' ' ' || true)"
echo "=== qt6-base: end ==="