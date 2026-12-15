let { Attrs, BuildSpec, Local, OutputData, Source, Test, .. } = import "minimal.ncl" in
let pkgconf = import "../pkgconf/build.ncl" in
let bash-bootstrap = import "../bash-bootstrap/build.ncl" in
let base-build = import "../base-build/build.ncl" in
let make = import "../make/build.ncl" in
let toolchain = import "../toolchain/build.ncl" in

let version = "1.6.0" in
{
  name = "xtrans",
  build_deps = [
    { file = "build.sh" } | Local,
    {
      url = "gs://minimal-staging-archives/xtrans-%{version}.tar.xz",
      sha256 = "faafea166bf2451a173d9d593352940ec6404145c5d1da5c213423ce4d359e92",
      extract = true,
      strip_prefix = "xtrans-%{version}",
    } | Source,
    base-build,
    make,
    toolchain,
  ],
  runtime_deps = [],

  cmd = "./build.sh",

  outputs = {
    includes = { glob = "usr/include/X11/Xtrans/**" } | OutputData,
    pkgconfig = { glob = "usr/share/pkgconfig/*.pc" } | OutputData,
  },
  attrs =
    {
      upstream_version = version,
      license_spdx = "X11",
    } | Attrs,

  tests = {
    smoketest =
      {
        class = 'Standalone,
        test_deps = [bash-bootstrap, pkgconf],
        cmds = [
          [
            "/usr/bin/bash",
            "-c",
            m%%%"
              set -e
              pkg-config --exists --print-errors xtrans
              test -s /usr/include/X11/Xtrans/Xtrans.h
              test -s /usr/include/X11/Xtrans/Xtransint.h
            "%%%
          ],
        ],
      } | Test,
  },
} | BuildSpec
