let { Attrs, BuildSpec, Local, OutputData, Source, Test, .. } = import "minimal.ncl" in
let pkgconf = import "../pkgconf/build.ncl" in
let bash-bootstrap = import "../bash-bootstrap/build.ncl" in
let base-build = import "../base-build/build.ncl" in
let toolchain = import "../toolchain/build.ncl" in
let ninja = import "../ninja/build.ncl" in
let meson = import "../meson/build.ncl" in

let version = "2026.2" in
{
  name = "xorgproto",
  build_deps = [
    { file = "build.sh" } | Local,
    {
      url = "gs://minimal-staging-archives/xorgproto-%{version}.tar.xz",
      sha256 = "3cb81ae5d703fd34089bc08f4999aae34c14822239552e2b97576e58ea0dad46",
      extract = true,
      strip_prefix = "xorgproto-%{version}",
    } | Source,
    base-build,
    toolchain,
    meson,
    ninja,
  ],
  runtime_deps = [],

  cmd = "./build.sh",

  outputs = {
    includes = { glob = "usr/include/**" } | OutputData,
    pkgconfig = { glob = "usr/share/pkgconfig/*.pc" } | OutputData,
  },
  attrs =
    {
      upstream_version = version,
      license_spdx = "BSD-2-Clause AND HPND AND HPND-sell-variant AND ICU AND MIT AND MIT-open-group AND SGI-B-2.0 AND SMLNJ AND X11 AND X11-distribute-modifications-variant",
    } | Attrs,

  tests = {
    smoketest =
      {
        class = 'Standalone,
        test_deps = [bash-bootstrap, toolchain, pkgconf],
        cmds = [
          [
            "/usr/bin/bash",
            "-c",
            m%%%"
              set -e
              cd /tmp
              pkg-config --exists --print-errors xproto
              gcc -x c - -o t -x none  <<'EOF'
              #include <X11/X.h>
              #include <X11/Xproto.h>
              int main(void) { return sizeof(xConnClientPrefix) == 0 || KeyPress != 2; }
              EOF
              ./t
            "%%%
          ],
        ],
      } | Test,
  },
} | BuildSpec
