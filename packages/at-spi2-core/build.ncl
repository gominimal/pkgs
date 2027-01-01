let { Attrs, BuildSpec, Local, OutputData, OutputLib, Source, Test, .. } = import "minimal.ncl" in
let bash-bootstrap = import "../bash-bootstrap/build.ncl" in
let base-build = import "../base-build/build.ncl" in
let toolchain = import "../toolchain/build.ncl" in
let meson = import "../meson/build.ncl" in
let ninja = import "../ninja/build.ncl" in
let pkgconf = import "../pkgconf/build.ncl" in

let glib = import "../glib/build.ncl" in
let atk = import "../atk/build.ncl" in
let dbus = import "../dbus/build.ncl" in
let libxml2 = import "../libxml2/build.ncl" in
let glibc = import "../glibc/build.ncl" in

let version = "2.62.2" in
{
  name = "at-spi2-core",
  build_deps = [
    { file = "build.sh" } | Local,
    {
      url = "gs://minimal-staging-archives/at-spi2-core-%{version}.tar.xz",
      sha256 = "7ce81820ddf873b8d930177e0790f730f60d22d8e0acee9ba8f75d8202598de3",
      extract = true,
      strip_prefix = "at-spi2-core-%{version}",
    } | Source,
    base-build,
    meson,
    ninja,
    pkgconf,
    toolchain,
  ],
  runtime_deps = [
    # libatk-bridge-2.0.so NEEDS libatk-1.0.so.0 (smoke-test finding).
    atk,
    glib,
    dbus,
    libxml2,
    glibc,
  ],

  cmd = "./build.sh",

  outputs = {
    libs = { glob = "usr/lib/lib{atspi,atk-bridge-2.0}.so*" } | OutputLib,
    includes = { glob = "usr/include/at-spi*/**" } | OutputData,
    pkgconfigs = { glob = "usr/lib/pkgconfig/{atk-bridge*,atspi*}.pc" } | OutputData,
  },
  attrs =
    {
      upstream_version = version,
      license_spdx = "LGPL-2.1-only",
    } | Attrs,

  tests = {
    smoketest =
      {
        class = 'Standalone,
        test_deps = [bash-bootstrap, toolchain],
        cmds = [
          [
            "/usr/bin/bash",
            "-c",
            m%%"
              set -e
              test -s /usr/include/at-spi-2.0/atspi/atspi.h
              gcc -x c - -o t -latspi <<'EOF'
              extern void atspi_init(void);
              int main(void) { void *volatile p = (void *)atspi_init; return p ? 0 : 1; }
              EOF
              ./t
            "%%
          ],
        ],
      } | Test,
  },
} | BuildSpec
