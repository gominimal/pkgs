let { subsetOf, Attrs, BuildSpec, Local, OutputBin, OutputData, OutputLib, Source, Test, .. } = import "minimal.ncl" in
let bash-bootstrap = import "../bash-bootstrap/build.ncl" in
let base = import "../base/build.ncl" in
let base-build = import "../base-build/build.ncl" in
let toolchain = import "../toolchain/build.ncl" in
let cmake = import "../cmake/build.ncl" in
let ninja = import "../ninja/build.ncl" in
let pkgconf = import "../pkgconf/build.ncl" in
let python = import "../python/build.ncl" in
let qt6-shadertools = import "../qt6-shadertools/build.ncl" in
let fontconfig = import "../fontconfig/build.ncl" in
let liberation-fonts = import "../liberation-fonts/build.ncl" in
let xorgproto = import "../xorgproto/build.ncl" in

let gcc-runtime = import "../gcc-runtime/build.ncl" in
let glibc = import "../glibc/build.ncl" in
let qt6-base = import "../qt6-base/build.ncl" in

# qtdeclarative: QtQml, QmlModels, QmlWorkerScript, Quick, QuickTemplates2,
# QuickControls2 (all styles, Basic included), QuickLayouts, QuickDialogs2,
# Qt.labs.settings, QuickTest, and the tools CXX-Qt and QML apps build with
# (qmlcachegen, qmltyperegistrar, qmlimportscanner) plus qml, qmllint,
# qmlformat. qsb (qt6-shadertools) bakes QtQuick's shaders at build time;
# python generates the bundled YARR regexp tables.
let version = "6.12.1" in
{
  name = "qt6-declarative",
  build_deps = [
    { file = "build.sh" } | Local,
    {
      # Mirror of https://download.qt.io/official_releases/qt/6.12/6.12.1/submodules/qtdeclarative-everywhere-src-6.12.1.tar.xz
      # (same sha256, which matches download.qt.io's published .sha256).
      url = "gs://minimal-staging-archives/qtdeclarative-everywhere-src-%{version}.tar.xz",
      sha256 = "91853e52d7ba958bfd85ea46b5efcf4a3b28b02e7bcd0e7c97a7b797ed6d1ecc",
      extract = true,
      strip_prefix = "qtdeclarative-everywhere-src-%{version}",
    } | Source,
    base-build,
    toolchain,
    cmake,
    ninja,
    pkgconf,
    python,
    qt6-shadertools,
    xorgproto,
  ],
  runtime_deps = [
    qt6-base,
    glibc,
    subsetOf gcc-runtime ["libgcc", "libstdcpp"],
  ],

  cmd = "./build.sh",
  build_args = { include version },

  outputs = {
    # runtime
    libs = { glob = "usr/lib/libQt6*.so*" } | OutputLib,
    plugins = { glob = "usr/lib/qt6/plugins/**" } | OutputLib,
    # QML modules: qmldir, .qml, .qmltypes and the module plugins (.so)
    qml = { glob = "usr/lib/qt6/qml/**", allow_executable = true } | OutputData,
    qml_plugins = { glob = "usr/lib/qt6/qml/**/*.so" } | OutputLib,
    # development
    staticlibs = { glob = "usr/lib/libQt6*.a" } | OutputLib,
    # object library (resources) that the static QmlTypeRegistrar's CMake target links
    objects = { glob = "usr/lib/objects-*/**" } | OutputLib,
    prls = { glob = "usr/lib/libQt6*.prl" } | OutputData,
    includes = { glob = "usr/include/qt6/**" } | OutputData,
    cmake_data = { glob = "usr/lib/cmake/**" } | OutputData,
    pkgconfigs = { glob = "usr/lib/pkgconfig/*.pc" } | OutputData,
    mkspecs = { glob = "usr/lib/qt6/mkspecs/**" } | OutputData,
    metatypes = { glob = "usr/lib/qt6/metatypes/**" } | OutputData,
    modules = { glob = "usr/lib/qt6/modules/**" } | OutputData,
    tools = { glob = "usr/lib/qt6/bin/*" } | OutputBin,
    libexec = { glob = "usr/lib/qt6/libexec/*" } | OutputBin,
    qml6 = { glob = "usr/bin/qml6" } | OutputBin,
    qmleasing6 = { glob = "usr/bin/qmleasing6" } | OutputBin,
    qmlpreview6 = { glob = "usr/bin/qmlpreview6" } | OutputBin,
    qmlscene6 = { glob = "usr/bin/qmlscene6" } | OutputBin,
  },

  tests = {
    # The "safe install check" shape: the qml runtime loads a Window that
    # imports QtQuick, QtQuick.Controls.Basic, QtQuick.Layouts, QtQuick.Window
    # and Qt.labs.settings (a Settings element), lays out a Basic Button, and
    # quits itself from a Timer after printing a marker. Headless: offscreen
    # platform + QtQuick's software scene graph. A missing module, plugin or
    # library fails the import, so the marker never prints. The fonts line
    # requires fontconfig to resolve a real font (Liberation Sans) for Qt; the
    # fonts are test_deps only: a desktop box picks its own, so none is a
    # runtime_dep.
    qml_offscreen =
      {
        class = 'Standalone,
        test_deps = [bash-bootstrap, fontconfig, liberation-fonts],
        cmds = [
          [
            "/usr/bin/bash",
            "-c",
            m%%"
              set -e
              export QT_QPA_PLATFORM=offscreen QT_QUICK_BACKEND=software XDG_CONFIG_HOME="$PWD" XDG_CACHE_HOME="$PWD" HOME="$PWD"
              printf '%s\n' \
                'import QtQuick' \
                'import QtQuick.Controls.Basic' \
                'import QtQuick.Layouts' \
                'import QtQuick.Window' \
                'import Qt.labs.settings' \
                '' \
                'Window {' \
                '    width: 200; height: 100; visible: true' \
                '    Settings { id: settings; property int runs: 7 }' \
                '    ColumnLayout {' \
                '        anchors.fill: parent' \
                '        Button { id: button; text: "ok"; Layout.fillWidth: true }' \
                '        Label { text: "runs " + settings.runs }' \
                '    }' \
                '    Timer {' \
                '        interval: 100; running: true' \
                '        onTriggered: {' \
                '            console.log("qml-marker-ok " + settings.runs + " " + (button.width > 0));' \
                '            const fams = Qt.fontFamilies();' \
                '            console.log("qml-fonts " + fams.length + " liberation=" + (fams.indexOf("Liberation Sans") >= 0));' \
                '            Qt.quit();' \
                '        }' \
                '    }' \
                '}' \
                > main.qml
              out=$(/usr/lib/qt6/bin/qml main.qml 2>&1) || { echo "$out"; exit 3; }
              echo "$out"
              [[ $out == *"qml-marker-ok 7 true"* ]]
              [[ $out == *"liberation=true"* ]]
              n=${out#*qml-fonts }; n=${n%% *}; (( n > 0 ))
            "%%
          ],
        ],
      } | Test,
    # Negative control for the test above: a bogus import must fail to load
    # and say which module is missing.
    qml_bogus_import_fails =
      {
        class = 'Standalone,
        test_deps = [bash-bootstrap],
        cmds = [
          [
            "/usr/bin/bash",
            "-c",
            m%%"
              export QT_QPA_PLATFORM=offscreen QT_QUICK_BACKEND=software HOME="$PWD"
              printf '%s\n' 'import QtQuick' 'import QtQuick.DoesNotExist' 'Item { Component.onCompleted: { console.log("qml-marker-ok"); Qt.quit() } }' > bad.qml
              if out=$(/usr/lib/qt6/bin/qml bad.qml 2>&1); then echo "$out"; exit 7; fi
              echo "$out"
              [[ $out != *"qml-marker-ok"* ]] && [[ $out == *"QtQuick.DoesNotExist"* ]]
            "%%
          ],
        ],
      } | Test,
    # The build-time tools a CXX-Qt / qt_add_qml_module build runs: qmlcachegen
    # compiles a QML file to C++, qmltyperegistrar and qmlimportscanner run,
    # qmlformat parses, and qmake reports the QML import dir they all use.
    qml_tools =
      {
        class = 'Standalone,
        test_deps = [bash-bootstrap],
        cmds = [
          [
            "/usr/bin/bash",
            "-c",
            m%%"
              set -e
              [ "$(/usr/bin/qmake6 -query QT_INSTALL_QML)" = /usr/lib/qt6/qml ]
              [ -f /usr/lib/qt6/qml/QtQuick/Controls/Basic/qmldir ]
              [ -f /usr/lib/qt6/qml/Qt/labs/settings/qmldir ]
              printf '%s\n' 'import QtQuick' 'Item { property int answer: 42 }' > T.qml
              /usr/lib/qt6/libexec/qmlcachegen --resource-path /T.qml -o T_qml.cpp T.qml
              [ -s T_qml.cpp ]
              /usr/lib/qt6/libexec/qmltyperegistrar --help > /dev/null
              /usr/lib/qt6/libexec/qmlimportscanner -qmlFiles T.qml -importPath /usr/lib/qt6/qml > imports.json
              [ -s imports.json ]
              /usr/lib/qt6/bin/qmlformat T.qml > /dev/null
            "%%
          ],
        ],
      } | Test,
    # What CXX-Qt's build does to find and use Qt, minus cargo: CMake locates
    # Qt through /usr/lib/cmake/Qt6 (find_package(Qt6 COMPONENTS Quick Qml)),
    # qt_add_qml_module runs qmltyperegistrar, qmlcachegen and qmlimportscanner,
    # Ninja builds a C++ QtQuick app, and the app runs offscreen on the software
    # scene graph, loads its QML module (a Basic Button) and quits from a Timer
    # after printing a marker. Fonts are test_deps for the Button's text only.
    cmake_qtquick_app =
      {
        class = 'Standalone,
        test_deps = [base, toolchain, cmake, ninja, xorgproto, fontconfig, liberation-fonts],
        cmds = [
          [
            "/usr/bin/bash",
            "-c",
            m%%"
              set -e
              export QT_QPA_PLATFORM=offscreen QT_QUICK_BACKEND=software XDG_CACHE_HOME="$PWD" HOME="$PWD"
              printf '%s\n' \
                'cmake_minimum_required(VERSION 3.16)' \
                'project(qtquick_smoke LANGUAGES CXX)' \
                'find_package(Qt6 6.12 REQUIRED COMPONENTS Quick Qml)' \
                'qt_standard_project_setup(REQUIRES 6.5)' \
                'qt_add_executable(smoke main.cpp)' \
                'qt_add_qml_module(smoke URI Smoke VERSION 1.0 QML_FILES Main.qml)' \
                'target_link_libraries(smoke PRIVATE Qt6::Quick Qt6::Qml)' \
                > CMakeLists.txt
              printf '%s\n' \
                '#include <QGuiApplication>' \
                '#include <QQmlApplicationEngine>' \
                'int main(int argc, char **argv) {' \
                '    QGuiApplication app(argc, argv);' \
                '    QQmlApplicationEngine engine;' \
                '    engine.loadFromModule("Smoke", "Main");' \
                '    if (engine.rootObjects().isEmpty()) return 3;' \
                '    return app.exec();' \
                '}' \
                > main.cpp
              printf '%s\n' \
                'import QtQuick' \
                'import QtQuick.Controls.Basic' \
                'Window {' \
                '    width: 100; height: 50; visible: true' \
                '    Button { text: "ok" }' \
                '    Timer { interval: 100; running: true; onTriggered: { console.log("cmake-qtquick-ok"); Qt.quit() } }' \
                '}' \
                > Main.qml
              cmake -S . -B build -G Ninja -DCMAKE_BUILD_TYPE=Release
              cmake --build build
              out=$(./build/smoke 2>&1) || { echo "$out"; exit 3; }
              echo "$out"
              [[ $out == *"cmake-qtquick-ok"* ]]
            "%%
          ],
        ],
      } | Test,
    # Negative controls for the test above, same project: (1) asking CMake for a
    # Qt component that does not exist must fail configure, so the positive run
    # really resolved Qt's packages; (2) the app built with a QML file importing a
    # module that does not exist must fail at run time without the marker.
    cmake_qtquick_app_negative =
      {
        class = 'Standalone,
        test_deps = [base, toolchain, cmake, ninja, xorgproto],
        cmds = [
          [
            "/usr/bin/bash",
            "-c",
            m%%"
              export QT_QPA_PLATFORM=offscreen QT_QUICK_BACKEND=software XDG_CACHE_HOME="$PWD" HOME="$PWD"
              printf '%s\n' \
                'cmake_minimum_required(VERSION 3.16)' \
                'project(qtquick_smoke LANGUAGES CXX)' \
                'find_package(Qt6 6.12 REQUIRED COMPONENTS Quick Qml)' \
                'qt_standard_project_setup(REQUIRES 6.5)' \
                'qt_add_executable(smoke main.cpp)' \
                'qt_add_qml_module(smoke URI Smoke VERSION 1.0 QML_FILES Main.qml)' \
                'target_link_libraries(smoke PRIVATE Qt6::Quick Qt6::Qml)' \
                > CMakeLists.txt
              printf '%s\n' \
                '#include <QGuiApplication>' \
                '#include <QQmlApplicationEngine>' \
                'int main(int argc, char **argv) {' \
                '    QGuiApplication app(argc, argv);' \
                '    QQmlApplicationEngine engine;' \
                '    engine.loadFromModule("Smoke", "Main");' \
                '    if (engine.rootObjects().isEmpty()) return 3;' \
                '    return app.exec();' \
                '}' \
                > main.cpp
              printf '%s\n' \
                'import QtQuick' \
                'import QtQuick.Controls.Basic' \
                'import QtQuick.DoesNotExist' \
                'Window {' \
                '    width: 100; height: 50; visible: true' \
                '    Button { text: "ok" }' \
                '    Timer { interval: 100; running: true; onTriggered: { console.log("cmake-qtquick-ok"); Qt.quit() } }' \
                '}' \
                > Main.qml
              mkdir nocomp
              printf '%s\n' 'cmake_minimum_required(VERSION 3.16)' 'project(nocomp LANGUAGES CXX)' 'find_package(Qt6 REQUIRED COMPONENTS NoSuchQtModule)' > nocomp/CMakeLists.txt
              if cmake -S nocomp -B nocomp/build -G Ninja; then echo "unknown Qt component configured"; exit 7; fi
              cmake -S . -B build -G Ninja -DCMAKE_BUILD_TYPE=Release || exit 4
              cmake --build build || exit 5
              if out=$(./build/smoke 2>&1); then echo "$out"; exit 8; fi
              echo "$out"
              [[ $out != *"cmake-qtquick-ok"* ]] && [[ $out == *"QtQuick.DoesNotExist"* ]]
            "%%
          ],
        ],
      } | Test,
  },

  attrs =
    {
      upstream_version = version,
      # REUSE headers: modules "LicenseRef-Qt-Commercial OR LGPL-3.0-only OR
      # GPL-2.0-only OR GPL-3.0-only" (492 files in src/qml, src/qmlcompiler,
      # tools), the tools "... OR GPL-3.0-only WITH Qt-GPL-exception-1.0" (110),
      # build system BSD-3-Clause; the commercial alternative is dropped.
      # Bundled code compiled in (each qt_attribution.json, REUSE.toml and file
      # header): QtQml's JavaScriptCore masm (assembler, disassembler, wtf,
      # yarr: BSD-2-Clause, five wtf headers BSD-3-Clause), QtQuick.Layouts'
      # yoga flexbox engine (MIT) and the Material style's Angular Material
      # shadows (MIT). masm's two Unlicense files are data, not built.
      license_spdx = "(LGPL-3.0-only OR GPL-2.0-only OR GPL-3.0-only) AND GPL-3.0-only WITH Qt-GPL-exception-1.0 AND BSD-3-Clause AND BSD-2-Clause AND MIT",
      # Version checks: repology's "qt" project (all Qt modules share one version);
      # version_check_url/_regex are not attrs minimal's closed Attrs contract has.
      repology_project = "qt",
    } | Attrs,
} | BuildSpec
