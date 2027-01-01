let { subsetOf, Attrs, BuildSpec, Local, OutputBin, OutputData, OutputLib, Source, Test, .. } = import "minimal.ncl" in
let bash-bootstrap = import "../bash-bootstrap/build.ncl" in
let base-build = import "../base-build/build.ncl" in
let toolchain = import "../toolchain/build.ncl" in
let cmake = import "../cmake/build.ncl" in
let ninja = import "../ninja/build.ncl" in
let pkgconf = import "../pkgconf/build.ncl" in
let xorgproto = import "../xorgproto/build.ncl" in

let gcc-runtime = import "../gcc-runtime/build.ncl" in
let glibc = import "../glibc/build.ncl" in
let qt6-base = import "../qt6-base/build.ncl" in

# qtshadertools: the QtShaderTools library and qsb, the shader baker that
# qtdeclarative runs at build time for QtQuick's own shaders. glslang and
# SPIRV-Cross are bundled in the tarball (src/3rdparty).
let version = "6.12.1" in
{
  name = "qt6-shadertools",
  build_deps = [
    { file = "build.sh" } | Local,
    {
      # Mirror of https://download.qt.io/official_releases/qt/6.12/6.12.1/submodules/qtshadertools-everywhere-src-6.12.1.tar.xz
      # (same sha256, which matches download.qt.io's published .sha256).
      url = "gs://minimal-staging-archives/qtshadertools-everywhere-src-%{version}.tar.xz",
      sha256 = "f8c5b9c91eca0927198918c537d1b4d515f96dc9a3b178a88a1ff1d2f85c7877",
      extract = true,
      strip_prefix = "qtshadertools-everywhere-src-%{version}",
    } | Source,
    base-build,
    toolchain,
    cmake,
    ninja,
    pkgconf,
    # qt6-base's CMake package resolves its X11 headers' dependencies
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
    libs = { glob = "usr/lib/libQt6ShaderTools.so*" } | OutputLib,
    qsb = { glob = "usr/lib/qt6/bin/qsb" } | OutputBin,
    prls = { glob = "usr/lib/libQt6ShaderTools.prl" } | OutputData,
    includes = { glob = "usr/include/qt6/**" } | OutputData,
    cmake_data = { glob = "usr/lib/cmake/**" } | OutputData,
    pkgconfigs = { glob = "usr/lib/pkgconfig/*.pc" } | OutputData,
    mkspecs = { glob = "usr/lib/qt6/mkspecs/**" } | OutputData,
    metatypes = { glob = "usr/lib/qt6/metatypes/**" } | OutputData,
    modules = { glob = "usr/lib/qt6/modules/**" } | OutputData,
  },

  tests = {
    # qsb bakes a GLSL fragment shader for the GLES/GL, HLSL and MSL targets
    # (runs glslang + SPIRV-Cross end to end) and dumps it back; a shader with
    # a syntax error must be rejected, so the pass is not vacuous.
    qsb_bake =
      {
        class = 'Standalone,
        test_deps = [bash-bootstrap],
        cmds = [
          [
            "/usr/bin/bash",
            "-c",
            m%%"
              set -e
              printf '%s\n' '#version 440' 'layout(location = 0) out vec4 fragColor;' 'void main() { fragColor = vec4(1.0, 0.0, 0.0, 1.0); }' > ok.frag
              /usr/lib/qt6/bin/qsb --glsl "100 es,120,150" --hlsl 50 --msl 12 -o ok.frag.qsb ok.frag
              [ -s ok.frag.qsb ]
              d=$(/usr/lib/qt6/bin/qsb -d ok.frag.qsb)
              [[ $d == *"Stage: Fragment"* ]]
              [[ $d == *"MSL"* ]]
              printf '%s\n' '#version 440' 'void main() { this is not glsl; }' > bad.frag
              if /usr/lib/qt6/bin/qsb -o bad.frag.qsb bad.frag; then exit 7; fi
            "%%
          ],
        ],
      } | Test,
  },

  attrs =
    {
      upstream_version = version,
      # REUSE headers: QtShaderTools "... LGPL-3.0-only OR GPL-2.0-only OR
      # GPL-3.0-only", qsb "GPL-3.0-only WITH Qt-GPL-exception-1.0" (commercial
      # alternative dropped). Bundled, per src/3rdparty/*/qt_attribution.json:
      # glslang "BSD-3-Clause AND LicenseRef-MIT-Khronos-old (= SPDX MIT-Khronos-old) AND Apache-2.0 AND
      # GPL-3.0-or-later WITH Bison-exception-2.2 AND AML-glslang", SPIRV-Cross
      # "Apache-2.0 AND LicenseRef-MIT-Khronos-old".
      license_spdx = "(LGPL-3.0-only OR GPL-2.0-only OR GPL-3.0-only) AND GPL-3.0-only WITH Qt-GPL-exception-1.0 AND BSD-3-Clause AND Apache-2.0 AND MIT-Khronos-old AND GPL-3.0-or-later WITH Bison-exception-2.2 AND AML-glslang",
      # Version checks: repology's "qt" project (all Qt modules share one version);
      # version_check_url/_regex are not attrs minimal's closed Attrs contract has.
      repology_project = "qt",
    } | Attrs,
} | BuildSpec
