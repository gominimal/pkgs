let { subsetOf, Attrs, BuildSpec, Local, OutputBin, OutputData, OutputLib, Source, Test, .. } = import "minimal.ncl" in
let bash-bootstrap = import "../bash-bootstrap/build.ncl" in
let base = import "../base/build.ncl" in
let toolchain = import "../toolchain/build.ncl" in
let cmake = import "../cmake/build.ncl" in
let ninja = import "../ninja/build.ncl" in
let pkgconf = import "../pkgconf/build.ncl" in

let gcc = import "../gcc/build.ncl" in
let glibc = import "../glibc/build.ncl" in
let qt6-base = import "../qt6-base/build.ncl" in

# Qt Shader Tools: libQt6ShaderTools and the `qsb` shader baker. Qt Quick
# (qt6-declarative) needs qsb at build time to compile its scene graph shaders,
# and so does an application that ships ShaderEffect shaders of its own.
# glslang and SPIRV-Cross are the copies bundled in the tarball. It installs
# into the layout qt6-base defines.
let version = "6.12.1" in
{
  name = "qt6-shadertools",
  build_deps = [
    { file = "build.sh" } | Local,
    {
      # Tag archive from Qt's official GitHub mirror. It matches the
      # download.qt.io release tarball apart from release-only files that the
      # build does not use.
      url = "https://github.com/qt/qtshadertools/archive/refs/tags/v%{version}.tar.gz",
      sha256 = "2d6bdf572eb4521dd5603ba04d81b0f8a3e750da9075bb2c2a134d921e5432d4",
      extract = true,
      strip_prefix = "qtshadertools-%{version}",
    } | Source,
    base,
    cmake,
    ninja,
    pkgconf,
    toolchain,
  ],
  runtime_deps = [
    glibc,
    qt6-base,
    subsetOf gcc ["libgcc", "libstdcpp"],
  ],

  cmd = "./build.sh",
  build_args = { include version },

  outputs = {
    tools = { glob = "usr/lib/qt6/bin/*" } | OutputBin,

    libs = { glob = "usr/lib/libQt6*.so*" } | OutputLib,

    prls = { glob = "usr/lib/libQt6*.prl" } | OutputData,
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
      # The library is LGPL-3.0-only OR GPL-2.0-only OR GPL-3.0-only; qsb is
      # GPL-3.0-only WITH Qt-GPL-exception-1.0.
      license_spdx = "(LGPL-3.0-only OR GPL-2.0-only OR GPL-3.0-only) AND GPL-3.0-only WITH Qt-GPL-exception-1.0",
      # Official Qt Project GitHub mirror (canonical forge: code.qt.io, reviewed on
      # codereview.qt-project.org); allowed by AGENTS.md "Official upstream mirrors"
      # for CPE/advisory coverage. Release tags sit at the same commits on both
      # (checked for v6.12.1).
      source_provenance = {
        category = 'GithubRepo,
        owner = "qt",
        repo = "qtshadertools",
      },
    } | Attrs,

  tests = {
    # Bake a fragment shader and read the result back. qsb is not one of the
    # tools upstream links into usr/bin, so it is called from Qt's own bin dir.
    qsb_bake =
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
              cat > t.frag <<'EOF'
              #version 440
              layout(location = 0) in vec2 uv;
              layout(location = 0) out vec4 fragColor;
              void main() { fragColor = vec4(uv, 0.0, 1.0); }
              EOF
              /usr/lib/qt6/bin/qsb --glsl '100 es,120,150' --hlsl 50 --msl 12 -o t.frag.qsb t.frag
              /usr/lib/qt6/bin/qsb --dump t.frag.qsb | grep -q 'Stage: Fragment'
            "%%
          ],
        ],
      } | Test,
  },
} | BuildSpec
