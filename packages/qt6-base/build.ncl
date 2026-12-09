let { subsetOf, Attrs, BuildSpec, Local, OutputBin, OutputData, OutputLib, Source, Test, .. } = import "minimal.ncl" in
let bash-bootstrap = import "../bash-bootstrap/build.ncl" in
let base = import "../base/build.ncl" in
let toolchain = import "../toolchain/build.ncl" in
let cmake = import "../cmake/build.ncl" in
let ninja = import "../ninja/build.ncl" in
let pkgconf = import "../pkgconf/build.ncl" in

let brotli = import "../brotli/build.ncl" in
let dbus = import "../dbus/build.ncl" in
let fontconfig = import "../fontconfig/build.ncl" in
let freetype = import "../freetype/build.ncl" in
let gcc = import "../gcc/build.ncl" in
let glib = import "../glib/build.ncl" in
let glibc = import "../glibc/build.ncl" in
let harfbuzz = import "../harfbuzz/build.ncl" in
let icu = import "../icu/build.ncl" in
let libglvnd = import "../libglvnd/build.ncl" in
let libjpeg-turbo = import "../libjpeg-turbo/build.ncl" in
let libpng = import "../libpng/build.ncl" in
let libxkbcommon = import "../libxkbcommon/build.ncl" in
let openssl = import "../openssl/build.ncl" in
let pcre2 = import "../pcre2/build.ncl" in
let sqlite = import "../sqlite/build.ncl" in
let zlib = import "../zlib/build.ncl" in
let zstd = import "../zstd/build.ncl" in

# Qt 6 base: Core, Gui, Widgets, Network, DBus, OpenGL, Sql, Test, Xml,
# Concurrent and PrintSupport, with their headers, CMake packages, pkg-config
# files, qmake and the build tools (moc, rcc, uic, ...).
#
# Layout (the one Arch and Fedora use, so qmake and CMake both report it):
#   usr/lib/libQt6*.so*          libraries
#   usr/include/qt6              headers
#   usr/lib/qt6/{bin,libexec}    tools; the user-facing ones are linked into
#                                usr/bin with a `6` suffix (qmake6, ...)
#   usr/lib/qt6/{plugins,qml,mkspecs,metatypes,modules}
#   usr/lib/cmake/Qt6*           CMake packages
# The other qt6-* packages (qt6-shadertools, qt6-declarative) install into the
# same directories.
#
# Platform plugins: offscreen, minimal, linuxfb and vnc. There is
# no xcb or wayland plugin yet: the xcb plugin needs xcb-util{,-cursor,-image,
# -keysyms,-renderutil,-wm} and wayland needs libwayland, none of which are
# packaged. A box has no display, so run with QT_QPA_PLATFORM=offscreen.
let version = "6.12.1" in
{
  name = "qt6-base",
  build_deps = [
    { file = "build.sh" } | Local,
    {
      # Tag archive from Qt's official GitHub mirror. It matches the
      # download.qt.io release tarball apart from release-only files that the
      # build does not use.
      url = "https://github.com/qt/qtbase/archive/refs/tags/v%{version}.tar.gz",
      sha256 = "70407e008298e9c5f2be993bc380ee7753774ed206aab31cf727d0e3c6dbe380",
      extract = true,
      strip_prefix = "qtbase-%{version}",
    } | Source,
    base,
    cmake,
    ninja,
    pkgconf,
    toolchain,
  ],
  # Whole packages, not library subsets: a consumer compiling against Qt needs
  # these packages' headers too (Qt6Gui's CMake package looks up OpenGL, and
  # Qt's public headers include zlib/GL headers in places).
  runtime_deps = [
    brotli,
    dbus,
    fontconfig,
    freetype,
    glib,
    glibc,
    harfbuzz,
    icu,
    libglvnd,
    libjpeg-turbo,
    libpng,
    libxkbcommon,
    openssl,
    pcre2,
    sqlite,
    zlib,
    zstd,
    subsetOf gcc ["libgcc", "libstdcpp"],
  ],

  cmd = "./build.sh",
  build_args = { include version },

  outputs = {
    # The user-facing links upstream installs (see build.sh).
    qmake6 = { glob = "usr/bin/qmake6" } | OutputBin,
    androiddeployqt6 = { glob = "usr/bin/androiddeployqt6" } | OutputBin,
    harmonydeployqt6 = { glob = "usr/bin/harmonydeployqt6" } | OutputBin,
    wasmdeployqt6 = { glob = "usr/bin/wasmdeployqt6" } | OutputBin,
    tools = { glob = "usr/lib/qt6/bin/*", allow_missing_interpreter = true } | OutputBin,
    # libexec holds programs plus two files that are not executables (a CMake
    # script and a Python module), so the programs are listed by name.
    # build.sh fails if upstream adds a file that neither glob covers.
    libexec =
      {
        glob = "usr/lib/qt6/libexec/{cmake_automoc_parser,moc,qlalr,qvkgen,rcc,syncqt,tracegen,tracepointgen,uic,qt-android-runner.py,qt-cmake-private,qt-cmake-standalone-test,qt-internal-configure-examples,qt-internal-configure-tests}",
        allow_missing_interpreter = true,
      } | OutputBin,
    libexec_data = { glob = "usr/lib/qt6/libexec/{qt-cmake-private-install.cmake,qt_cyclonedx_generator.py}", allow_executable = true } | OutputData,

    libs = { glob = "usr/lib/libQt6*.{so*,a}" } | OutputLib,
    plugins = { glob = "usr/lib/qt6/plugins/**" } | OutputLib,

    prls = { glob = "usr/lib/libQt6*.prl" } | OutputData,
    mkspecs = { glob = "usr/lib/qt6/mkspecs/**", allow_executable = true } | OutputData,
    metatypes = { glob = "usr/lib/qt6/metatypes/**" } | OutputData,
    modules = { glob = "usr/lib/qt6/modules/**" } | OutputData,
    cmake_data = { glob = "usr/lib/cmake/**", allow_executable = true } | OutputData,
    pkgconfigs = { glob = "usr/lib/pkgconfig/*.pc" } | OutputData,
    includes = { glob = "usr/include/qt6/**" } | OutputData,
    share = { glob = "usr/share/qt6/**" } | OutputData,
  },

  attrs =
    {
      upstream_version = version,
      # Libraries are LGPL-3.0-only OR GPL-2.0-only OR GPL-3.0-only; the tools
      # (qmake, moc, rcc, uic, ...) are GPL-3.0-only WITH Qt-GPL-exception-1.0.
      license_spdx = "(LGPL-3.0-only OR GPL-2.0-only OR GPL-3.0-only) AND GPL-3.0-only WITH Qt-GPL-exception-1.0",
      # Official Qt Project GitHub mirror (canonical forge: code.qt.io, reviewed on
      # codereview.qt-project.org); allowed by AGENTS.md "Official upstream mirrors"
      # for CPE/advisory coverage. Release tags sit at the same commits on both
      # (checked for v6.12.1).
      source_provenance = {
        category = 'GithubRepo,
        owner = "qt",
        repo = "qtbase",
      },
    } | Attrs,

  tests = {
    qmake_query =
      {
        class = 'Standalone,
        test_deps = [bash-bootstrap],
        cmds = [
          [
            "/usr/bin/bash",
            "-c",
            m%%"
              set -e
              test "$(qmake6 -query QT_VERSION)" = "%{version}"
              test "$(qmake6 -query QT_INSTALL_HEADERS)" = /usr/include/qt6
              test -x "$(qmake6 -query QT_INSTALL_LIBEXECS)/moc"
            "%%
          ],
        ],
      } | Test,
    # Compile, moc and run a QObject with a signal under the offscreen
    # platform: proves the headers, moc, libQt6Core/Gui and a platform plugin.
    compile_and_run =
      {
        class = 'Standalone,
        test_deps = [bash-bootstrap, base, toolchain, pkgconf],
        cmds = [
          [
            "/usr/bin/bash",
            "-c",
            m%%"
              set -e
              cd /tmp
              cat > t.cpp <<'EOF'
              #include <QGuiApplication>
              #include <QObject>
              #include <QTimer>
              class Counter : public QObject {
                Q_OBJECT
              public:
                int n = 0;
              signals:
                void bumped(int n);
              public slots:
                void bump() { emit bumped(++n); }
              };
              int main(int argc, char **argv) {
                QGuiApplication app(argc, argv);
                Counter c;
                int seen = 0;
                QObject::connect(&c, &Counter::bumped, [&](int n) { seen = n; app.quit(); });
                QTimer::singleShot(0, &c, &Counter::bump);
                app.exec();
                return seen == 1 && app.platformName() == "offscreen" ? 0 : 1;
              }
              #include "t.moc"
              EOF
              "$(qmake6 -query QT_INSTALL_LIBEXECS)/moc" t.cpp -o t.moc
              g++ -std=c++17 -fPIC t.cpp -o t $(pkg-config --cflags --libs Qt6Gui)
              QT_QPA_PLATFORM=offscreen ./t
            "%%
          ],
        ],
      } | Test,
  },
} | BuildSpec
