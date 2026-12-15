let { Attrs, BuildSpec, Local, OutputBin, OutputData, OutputLib, Source, Test, .. } = import "minimal.ncl" in
let base-build = import "../base-build/build.ncl" in
let bash-bootstrap = import "../bash-bootstrap/build.ncl" in
let meson = import "../meson/build.ncl" in
let ninja = import "../ninja/build.ncl" in
let pkgconf = import "../pkgconf/build.ncl" in
let toolchain = import "../toolchain/build.ncl" in
let expat = import "../expat/build.ncl" in
let glibc = import "../glibc/build.ncl" in

let version = "1.16.6" in
{
  name = "dbus",
  build_deps = [
    { file = "build.sh" } | Local,
    {
      url = "gs://minimal-staging-archives/dbus-%{version}.tar.xz",
      sha256 = "b22886548ec21a2a8347b47f32f0b97ec911c4cac86c421dc1e9ac52ed4d354a",
      extract = true,
      strip_prefix = "dbus-%{version}",
    } | Source,
    base-build,
    meson,
    ninja,
    pkgconf,
    toolchain,
    expat,
  ],
  runtime_deps = [
    expat,
    glibc,
  ],

  cmd = "./build.sh",
  outputs = {
    bins = { glob = "usr/bin/dbus-*" } | OutputBin,
    libs = { glob = "usr/lib/libdbus-1.so*" } | OutputLib,
    includes = { glob = "usr/include/**" } | OutputData,
    arch-includes = { glob = "usr/lib/dbus-1.0/include/**" } | OutputData,
    pkgconfig = { glob = "usr/lib/pkgconfig/*.pc" } | OutputData,
    # DBus1Config.cmake: Qt's FindWrapDBus1 finds libdbus only through it.
    cmake_data = { glob = "usr/lib/cmake/DBus1/**" } | OutputData,
  },
  tests = {
    smoketest =
      {
        class = 'Standalone,
        test_deps = [bash-bootstrap],
        cmds = [
          ["/bin/bash", "-c", "test -f /usr/lib/libdbus-1.so.3 || test -f /usr/lib/x86_64-linux-gnu/libdbus-1.so.3"],
        ],
      } | Test,
  },
  attrs =
    {
      upstream_version = version,
      license_spdx = "(AFL-2.1 OR GPL-2.0-or-later) AND GPL-2.0-or-later",
    } | Attrs,
} | BuildSpec
