# Imported from Wolfi `qt6-qtbase` by `pkgmgr import wolfi` (cmake build).
# TODO: REVIEWER — verify deps/outputs/runtime_deps + the build.sh opts.
let { subsetOf, Attrs, BuildSpec, Local, OutputData, Source, Test, .. } = import "minimal.ncl" in
let base = import "../base/build.ncl" in
let cmake = import "../cmake/build.ncl" in
let ninja = import "../ninja/build.ncl" in
let pkgconf = import "../pkgconf/build.ncl" in
let toolchain = import "../toolchain/build.ncl" in
let glibc = import "../glibc/build.ncl" in
let gcc = import "../gcc/build.ncl" in
let version = "6.12.1" in
{
  name = "qt6-base",
  build_deps = [
    { file = "build.sh" } | Local,
    base,
    cmake,
    ninja,
    pkgconf,
    toolchain,
    glibc,
    gcc,
    {
      url = "https://github.com/qt/qtbase/archive/refs/tags/v%{version}.tar.gz",
      sha256 = "70407e008298e9c5f2be993bc380ee7753774ed206aab31cf727d0e3c6dbe380",
      extract = true,
      strip_prefix = "qtbase-%{version}",
    } | Source,
  ],
  cmd = "./build.sh",
  outputs = {
    # Discovery catch-all — rerun with `--from-build <artifact>` to refine
    # into precise, typed outputs (bins/libs/includes/…).
    everything = { glob = "usr/**", allow_executable = true } | OutputData,
  },
  # TODO: REVIEWER — trim to the shared libraries the binary actually links (ldd the build).
  runtime_deps = [glibc, subsetOf gcc ["libgcc", "libstdcpp"]],
  attrs =
    {
      upstream_version = version,
      source_provenance = { category = 'GithubRepo, owner = "qt", repo = "qtbase" },
      license_spdx = "LGPL-3.0-or-later",
    } | Attrs,
  tests = {
    smoke =
      {
        class = 'Standalone,
        test_deps = [base, toolchain, pkgconf],
        cmds = [
          # TODO: REVIEWER — ported from the Wolfi test block; verify each
          # against minimal's toolchain (bins on PATH, flags supported).
          ["/bin/bash", "-c", "test -f /usr/lib/qt6/plugins/tls/libqopensslbackend.so"],
          ["/bin/bash", "-c", "cat > test_qt.cpp << 'EOF'\n#include <QCoreApplication>\n#include <QString>\n#include <QStringList>\n#include <iostream>\n\nint main(int argc, char *argv[]) {\n    QCoreApplication app(argc, argv);\n\n    // Test QString operations\n    QString hello = \"Hello, Qt6!\";\n    if (hello.isEmpty()) {\n        std::cerr << \"ERROR: QString is empty\" << std::endl;\n        return 1;\n    }\n\n    // Test string splitting\n    QString csv = \"one,two,three\";\n    QStringList parts = csv.split(\",\");\n    if (parts.size() != 3) {\n        std::cerr << \"ERROR: split produced \" << parts.size() << \" parts, expected 3\" << std::endl;\n        return 1;\n    }\n\n    // Test string contains\n    if (!hello.contains(\"Qt6\")) {\n        std::cerr << \"ERROR: contains check failed\" << std::endl;\n        return 1;\n    }\n\n    std::cout << hello.toStdString() << std::endl;\n    std::cout << \"Qt version: \" << qVersion() << std::endl;\n    return 0;\n}\nEOF\ng++ $(pkg-config --cflags Qt6Core) test_qt.cpp -o test_qt $(pkg-config --libs Qt6Core)\noutput=$(./test_qt)\necho \"$output\" | grep -q \"Hello, Qt6!\"\necho \"$output\" | grep -q \"Qt version:\""],
        ],
      } | Test,
  },
} | BuildSpec
