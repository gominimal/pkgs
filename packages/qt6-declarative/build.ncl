let { subsetOf, Attrs, BuildSpec, Local, OutputBin, OutputData, OutputLib, Source, Test, .. } = import "minimal.ncl" in
let bash-bootstrap = import "../bash-bootstrap/build.ncl" in
let base = import "../base/build.ncl" in
let toolchain = import "../toolchain/build.ncl" in
let cmake = import "../cmake/build.ncl" in
let ninja = import "../ninja/build.ncl" in
let pkgconf = import "../pkgconf/build.ncl" in
let python = import "../python/build.ncl" in

let gcc = import "../gcc/build.ncl" in
let glibc = import "../glibc/build.ncl" in
let qt6-base = import "../qt6-base/build.ncl" in
let qt6-shadertools = import "../qt6-shadertools/build.ncl" in

# Qt 6 declarative: the QML engine, Qt Quick, Qt Quick Controls (Basic, Fusion,
# Material, Universal, Imagine, FluentWinUI3), Layouts, Dialogs, Shapes and the
# Qt.labs modules (settings, platform, folderlistmodel, ...), with headers,
# CMake packages and the QML tooling (qml, qmllint, qmlformat, qmlcachegen,
# qmltyperegistrar, ...). QML modules land in usr/lib/qt6/qml; the rest
# follows the layout qt6-base defines.
#
# Not built: Qt Quick VectorImage and svgtoqml (need qtsvg) and qmlls (needs
# qtlanguageserver); neither module is packaged.
#
# qt6-base has no xcb or wayland platform plugin yet, so a Quick window in a
# box runs with QT_QPA_PLATFORM=offscreen, and QT_QUICK_BACKEND=software
# because there is no GL driver behind libglvnd.
let version = "6.12.1" in
{
  name = "qt6-declarative",
  build_deps = [
    { file = "build.sh" } | Local,
    {
      # Tag archive from Qt's official GitHub mirror. It matches the
      # download.qt.io release tarball apart from release-only files that the
      # build does not use.
      url = "https://github.com/qt/qtdeclarative/archive/refs/tags/v%{version}.tar.gz",
      sha256 = "6378c7427d618f61c2ee2f6f848bf65f0ff38cb5319de6ed86eb35566c7baa9e",
      extract = true,
      strip_prefix = "qtdeclarative-%{version}",
    } | Source,
    base,
    cmake,
    ninja,
    pkgconf,
    # Qt QML's configure requires a Python interpreter (build-time code generation).
    python,
    toolchain,
  ],
  # qt6-shadertools is a runtime dep because Qt6Quick's CMake package makes
  # qsb available to applications (qt_add_shaders), and they expect to find it.
  runtime_deps = [
    glibc,
    qt6-base,
    qt6-shadertools,
    subsetOf gcc ["libgcc", "libstdcpp"],
  ],

  cmd = "./build.sh",
  build_args = { include version },

  outputs = {
    # The user-facing links upstream installs; the other tools (qmllint,
    # qmlformat, ...) are in usr/lib/qt6/bin only.
    qml6 = { glob = "usr/bin/qml6" } | OutputBin,
    qmleasing6 = { glob = "usr/bin/qmleasing6" } | OutputBin,
    qmlpreview6 = { glob = "usr/bin/qmlpreview6" } | OutputBin,
    qmlscene6 = { glob = "usr/bin/qmlscene6" } | OutputBin,
    tools = { glob = "usr/lib/qt6/bin/*", allow_missing_interpreter = true } | OutputBin,
    libexec = { glob = "usr/lib/qt6/libexec/*", allow_missing_interpreter = true } | OutputBin,

    libs = { glob = "usr/lib/libQt6*.{so*,a}" } | OutputLib,
    plugins = { glob = "usr/lib/qt6/plugins/**" } | OutputLib,
    qml = { glob = "usr/lib/qt6/qml/**", allow_data = true } | OutputLib,

    prls = { glob = "usr/lib/libQt6*.prl" } | OutputData,
    # Object files the static QmlTypeRegistrarPrivate CMake target links by path.
    objects = { glob = "usr/lib/objects-*/**" } | OutputLib,
    mkspecs = { glob = "usr/lib/qt6/mkspecs/**" } | OutputData,
    metatypes = { glob = "usr/lib/qt6/metatypes/**" } | OutputData,
    modules = { glob = "usr/lib/qt6/modules/**" } | OutputData,
    cmake_data = { glob = "usr/lib/cmake/**" } | OutputData,
    pkgconfigs = { glob = "usr/lib/pkgconfig/*.pc" } | OutputData,
    includes = { glob = "usr/include/qt6/**" } | OutputData,
  },

  attrs =
    {
      upstream_version = version,
      # Libraries are LGPL-3.0-only OR GPL-2.0-only OR GPL-3.0-only; the tools
      # (qmllint, qmlcachegen, ...) are GPL-3.0-only WITH Qt-GPL-exception-1.0.
      license_spdx = "(LGPL-3.0-only OR GPL-2.0-only OR GPL-3.0-only) AND GPL-3.0-only WITH Qt-GPL-exception-1.0",
      # Official Qt Project GitHub mirror (canonical forge: code.qt.io, reviewed on
      # codereview.qt-project.org); allowed by AGENTS.md "Official upstream mirrors"
      # for CPE/advisory coverage. Release tags sit at the same commits on both
      # (checked for v6.12.1).
      source_provenance = {
        category = 'GithubRepo,
        owner = "qt",
        repo = "qtdeclarative",
      },
    } | Attrs,

  tests = {
    # Load a window that imports every module a Quick Controls desktop app
    # starts from, pinned to the Basic style, and quit from inside QML. The
    # `qml` runtime exits non-zero if any import or type fails to resolve.
    quick_controls_basic =
      {
        class = 'Standalone,
        test_deps = [bash-bootstrap, base],
        cmds = [
          [
            "/usr/bin/bash",
            "-c",
            m%%"
              set -e
              cd /tmp
              export HOME=/tmp XDG_RUNTIME_DIR=/tmp
              cat > main.qml <<'EOF'
              import QtQuick
              import QtQuick.Window
              import QtQuick.Layouts
              import QtQuick.Controls
              import QtQuick.Controls.Basic as Basic
              import Qt.labs.settings as Labs

              ApplicationWindow {
                  id: win
                  width: 320; height: 200; visible: true
                  Labs.Settings { id: settings; category: "t"; property int runs: 0 }
                  ColumnLayout {
                      anchors.fill: parent
                      Label { text: "runs " + settings.runs; Layout.fillWidth: true }
                      Basic.Button { id: button; text: "ok"; Layout.alignment: Qt.AlignHCenter }
                      Slider { from: 0; to: 10; value: 3 }
                  }
                  Timer {
                      interval: 200; running: true
                      onTriggered: {
                          settings.runs += 1
                          console.log("style-ok", button.implicitWidth > 0, button.Window.window === win)
                          Qt.quit()
                      }
                  }
              }
              EOF
              QT_QPA_PLATFORM=offscreen QT_QUICK_BACKEND=software QT_QUICK_CONTROLS_STYLE=Basic \
                qml6 main.qml 2>&1 | tee out.txt
              grep -q 'style-ok true true' out.txt
              ! grep -qi 'is not installed\|is not a type\|failed to load' out.txt
              /usr/lib/qt6/bin/qmllint main.qml
            "%%
          ],
        ],
      } | Test,
    # qmlcachegen/qmltyperegistrar are what a CMake or CXX-Qt build invokes.
    dev_tools =
      {
        class = 'Standalone,
        test_deps = [bash-bootstrap],
        cmds = [
          [
            "/usr/bin/bash",
            "-c",
            m%%"
              set -e
              d=$(qmake6 -query QT_INSTALL_LIBEXECS)
              test -x "$d/qmlcachegen" && test -x "$d/qmltyperegistrar"
              test -f /usr/lib/cmake/Qt6QuickControls2/Qt6QuickControls2Config.cmake
              test -f /usr/lib/qt6/qml/QtQuick/Controls/Basic/qmldir
              test -f /usr/lib/qt6/qml/Qt/labs/settings/qmldir
              test -f /usr/include/qt6/QtQml/QQmlApplicationEngine
            "%%
          ],
        ],
      } | Test,
  },
} | BuildSpec
