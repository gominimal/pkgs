let { subsetOf, Attrs, BuildSpec, Local, OutputBin, OutputData, OutputLib, Source, Test, .. } = import "minimal.ncl" in
let bash-bootstrap = import "../bash-bootstrap/build.ncl" in
let base = import "../base/build.ncl" in
let toolchain = import "../toolchain/build.ncl" in
let cmake = import "../cmake/build.ncl" in
let ninja = import "../ninja/build.ncl" in
let pkgconf = import "../pkgconf/build.ncl" in
let xorgproto = import "../xorgproto/build.ncl" in

let dbus = import "../dbus/build.ncl" in
let fontconfig = import "../fontconfig/build.ncl" in
let freetype = import "../freetype/build.ncl" in
let gcc = import "../gcc/build.ncl" in
let glibc = import "../glibc/build.ncl" in
let harfbuzz = import "../harfbuzz/build.ncl" in
let icu = import "../icu/build.ncl" in
let libdrm = import "../libdrm/build.ncl" in
let libjpeg-turbo = import "../libjpeg-turbo/build.ncl" in
let libpng = import "../libpng/build.ncl" in
let libx11 = import "../libx11/build.ncl" in
let libxcb = import "../libxcb/build.ncl" in
let libxkbcommon = import "../libxkbcommon/build.ncl" in
let mesa = import "../mesa/build.ncl" in
let openssl = import "../openssl/build.ncl" in
let pcre2 = import "../pcre2/build.ncl" in
let sqlite = import "../sqlite/build.ncl" in
let xcb-util = import "../xcb-util/build.ncl" in
let xcb-util-cursor = import "../xcb-util-cursor/build.ncl" in
let xcb-util-image = import "../xcb-util-image/build.ncl" in
let xcb-util-keysyms = import "../xcb-util-keysyms/build.ncl" in
let xcb-util-renderutil = import "../xcb-util-renderutil/build.ncl" in
let xcb-util-wm = import "../xcb-util-wm/build.ncl" in
let zlib = import "../zlib/build.ncl" in
let zstd = import "../zstd/build.ncl" in

# Seeded by `pkgmgr import wolfi qt6-qtbase` (Wolfi qt6-qtbase 6.12.1), then
# configured per the Qt 6 plan: renamed qt6-base (the Arch/Alpine/Debian name,
# and the scheme of qt6-shadertools / qt6-declarative), typed outputs, real
# runtime_deps, LTO off.
#
# qtbase: QtCore, Gui, Widgets, Network (OpenSSL backend), DBus, Sql (sqlite),
# Concurrent, Xml, Test, PrintSupport, OpenGL (GLES2 over EGL; see build.sh),
# and the xcb, offscreen, minimal, linuxfb and vnc platform plugins. Bundled:
# double-conversion, libb2, md4c. Off: cups, journald, glib, vulkan, eglfs,
# gssapi, libproxy, brotli, wayland (qtwayland is its own module).
let version = "6.12.1" in
{
  name = "qt6-base",
  build_deps = [
    { file = "build.sh" } | Local,
    {
      # From `pkgmgr import wolfi qt6-qtbase`: the v6.12.1 tag archive. The tag
      # peels to 5af1a37e31a869cd6eb8a73d82e2c71a450e6634, Wolfi's expected-commit,
      # and the tree equals download.qt.io's qtbase-everywhere-src-6.12.1.tar.xz
      # except for that tarball's .release-timestamp.
      # Mirror of https://github.com/qt/qtbase/archive/refs/tags/v6.12.1.tar.gz (same sha256).
      url = "gs://minimal-staging-archives/qt/qtbase/v%{version}.tar.gz",
      sha256 = "70407e008298e9c5f2be993bc380ee7753774ed206aab31cf727d0e3c6dbe380",
      extract = true,
      strip_prefix = "qtbase-%{version}",
    } | Source,
    base,
    toolchain,
    cmake,
    ninja,
    pkgconf,
    xorgproto,
  ],
  runtime_deps = [
    dbus,
    fontconfig,
    freetype,
    glibc,
    harfbuzz,
    icu,
    libdrm,
    libjpeg-turbo,
    libpng,
    libx11,
    libxcb,
    libxkbcommon,
    mesa,
    openssl,
    pcre2,
    sqlite,
    xcb-util,
    xcb-util-cursor,
    xcb-util-image,
    xcb-util-keysyms,
    xcb-util-renderutil,
    xcb-util-wm,
    zlib,
    zstd,
    subsetOf gcc ["libgcc", "libstdcpp"],
  ],

  cmd = "./build.sh",
  build_args = { include version },

  outputs = {
    # runtime
    libs = { glob = "usr/lib/libQt6*.so*" } | OutputLib,
    plugins = { glob = "usr/lib/qt6/plugins/**" } | OutputLib,
    # development: headers, CMake packages, qmake data, host tools
    staticlibs = { glob = "usr/lib/libQt6*.a" } | OutputLib,
    prls = { glob = "usr/lib/libQt6*.prl" } | OutputData,
    includes = { glob = "usr/include/qt6/**" } | OutputData,
    cmake_data = { glob = "usr/lib/cmake/**" } | OutputData,
    pkgconfigs = { glob = "usr/lib/pkgconfig/*.pc" } | OutputData,
    mkspecs = { glob = "usr/lib/qt6/mkspecs/**", allow_executable = true } | OutputData,
    metatypes = { glob = "usr/lib/qt6/metatypes/**" } | OutputData,
    modules = { glob = "usr/lib/qt6/modules/**" } | OutputData,
    # wayland protocol XML (for qtwayland's scanner) and the JSON schema.
    data = { glob = "usr/share/qt6/**" } | OutputData,
    # qt-cmake & co are sh scripts, qt-testrunner.py a python one: dev-only helpers.
    tools = { glob = "usr/lib/qt6/bin/*", allow_missing_interpreter = true } | OutputBin,
    libexec = { glob = "usr/lib/qt6/libexec/{cmake_automoc_parser,moc,qlalr,qvkgen,rcc,syncqt,tracegen,tracepointgen,uic,qt-cmake-private,qt-cmake-standalone-test,qt-internal-configure-examples,qt-internal-configure-tests}", allow_missing_interpreter = true } | OutputBin,
    # no shebang (run as `python3 x.py` / `cmake -P`), so data, not bins
    libexec_scripts = { glob = "usr/lib/qt6/libexec/*.{py,cmake}" } | OutputData,
    qmake6 = { glob = "usr/bin/qmake6" } | OutputBin,
  },

  tests = {
    # CXX-Qt finds Qt by running qmake (qmake6 first): it must run and report
    # this release, which also proves its compiled-in prefix resolves.
    qmake_version =
      {
        class = 'Standalone,
        test_deps = [bash-bootstrap],
        cmds = [
          ["/usr/bin/bash", "-c", "v=$(/usr/bin/qmake6 -query QT_VERSION) && [ \"$v\" = '%{version}' ] && [ \"$(/usr/bin/qmake6 -query QT_INSTALL_PLUGINS)\" = /usr/lib/qt6/plugins ]"],
        ],
      } | Test,
    # A QtCore program built from Qt6Core.pc and run: headers, .pc, the .so
    # link and the runtime closure (icu, pcre2, zstd, libstdc++) together.
    core_program =
      {
        class = 'Standalone,
        test_deps = [bash-bootstrap, toolchain, pkgconf],
        cmds = [
          [
            "/usr/bin/bash",
            "-c",
            m%%"
              set -e
              g++ -x c++ - -o t $(pkg-config --cflags --libs Qt6Core) <<'EOF'
              #include <QCoreApplication>
              #include <QRegularExpression>
              #include <QStringList>
              #include <cstdio>
              int main(int argc, char **argv) {
                QCoreApplication app(argc, argv);
                QStringList p = QStringLiteral("one,two,three").split(u',');
                if (p.size() != 3) return 2;
                if (!QRegularExpression(QStringLiteral("^t\\w+e$")).match(p[2]).hasMatch()) return 3;
                if (QString::fromUtf8(qVersion()) != QStringLiteral("%%{version}")) return 4;
                std::puts("qtcore-ok");
                return 0;
              }
              EOF
              [ "$(./t)" = qtcore-ok ]
            "%%
          ],
        ],
      } | Test,
    # The headless "safe install check" path: QGuiApplication on the offscreen
    # platform plugin (loaded from the plugins dir), rendering text into a
    # QImage through fontconfig/freetype/harfbuzz. Fails if the plugin is
    # missing or does not load.
    gui_offscreen =
      {
        class = 'Standalone,
        test_deps = [bash-bootstrap, toolchain, pkgconf],
        cmds = [
          [
            "/usr/bin/bash",
            "-c",
            m%%"
              set -e
              g++ -x c++ - -o t $(pkg-config --cflags --libs Qt6Gui) <<'EOF'
              #include <QGuiApplication>
              #include <QImage>
              #include <QPainter>
              #include <cstdio>
              int main(int argc, char **argv) {
                QGuiApplication app(argc, argv);
                if (QGuiApplication::platformName() != QStringLiteral("offscreen")) return 2;
                QImage img(64, 32, QImage::Format_ARGB32);
                img.fill(Qt::white);
                QPainter p(&img);
                p.fillRect(0, 0, 8, 8, Qt::red);
                p.drawText(10, 20, QStringLiteral("Qt"));
                p.end();
                if (img.pixel(1, 1) != qRgb(255, 0, 0)) return 3;
                std::puts("qtgui-offscreen-ok");
                return 0;
              }
              EOF
              [ "$(QT_QPA_PLATFORM=offscreen ./t)" = qtgui-offscreen-ok ]
            "%%
          ],
        ],
      } | Test,
    # The OpenSSL TLS backend plugin is installed AND is the backend QtNetwork
    # loads (supportsSsl() is false if libssl/libcrypto do not resolve).
    tls_openssl =
      {
        class = 'Standalone,
        test_deps = [bash-bootstrap, toolchain, pkgconf],
        cmds = [
          [
            "/usr/bin/bash",
            "-c",
            m%%"
              set -e
              [ -f /usr/lib/qt6/plugins/tls/libqopensslbackend.so ]
              g++ -x c++ - -o t $(pkg-config --cflags --libs Qt6Network) <<'EOF'
              #include <QCoreApplication>
              #include <QSslSocket>
              #include <cstdio>
              int main(int argc, char **argv) {
                QCoreApplication app(argc, argv);
                if (!QSslSocket::availableBackends().contains(QStringLiteral("openssl"))) return 2;
                if (QSslSocket::activeBackend() != QStringLiteral("openssl")) return 3;
                if (!QSslSocket::supportsSsl()) return 4;
                std::puts("qt-tls-openssl-ok");
                return 0;
              }
              EOF
              [ "$(./t)" = qt-tls-openssl-ok ]
            "%%
          ],
        ],
      } | Test,
  },

  attrs =
    {
      upstream_version = version,
      # From the REUSE headers (LICENSES/, REUSE.toml): module code (3541 files
      # in src/{corelib,gui,network,widgets,dbus,sql,plugins}) is
      # "LicenseRef-Qt-Commercial OR LGPL-3.0-only OR GPL-2.0-only OR GPL-3.0-only";
      # the host tools (moc, rcc, uic, qmake, ...: src/tools, qmake/) are
      # "... OR GPL-3.0-only WITH Qt-GPL-exception-1.0"; the CMake/mkspecs build
      # system shipped for consumers is BSD-3-Clause. The commercial alternative
      # is not ours to offer, so it is dropped. Not Wolfi's "LGPL-3.0-or-later"
      # (no file says or-later) and not the importer's "BSD-3-Clause" (that is
      # only the build-system files). The only GPL-3.0-only module code is the
      # wasm platform plugin, which is not built. Bundled double-conversion
      # (BSD-3-Clause), libb2 (CC0-1.0), md4c (MIT): see src/3rdparty/*/qt_attribution.json.
      license_spdx = "(LGPL-3.0-only OR GPL-2.0-only OR GPL-3.0-only) AND GPL-3.0-only WITH Qt-GPL-exception-1.0 AND BSD-3-Clause",
      # The importer emitted source_provenance 'GithubRepo qt/qtbase. github.com/qt
      # is Qt's own mirror of code.qt.io, but AGENTS.md's mirror exception is a
      # closed list (glib, libxml2, libxslt), so it is left out here.
      # Version checks go through repology's "qt" project (all Qt modules share
      # one version). pkgmgr's custom URL+regex tier (version_check_url /
      # version_check_regex) would read download.qt.io/official_releases/qt/, but
      # minimal's Attrs contract is closed and has no such attrs.
      repology_project = "qt",
    } | Attrs,
} | BuildSpec
