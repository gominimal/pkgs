let { standaloneTest, BuildSpec, Local, OutputBin, OutputData, OutputLib, Source, Test, .. } = import "minimal.ncl" in
# base-bootstrap, not base: base carries procps-ng at runtime (gominimal/pkgs#1841)
let base-bootstrap = import "../base-bootstrap/build.ncl" in
let bash-bootstrap = import "../bash-bootstrap/build.ncl" in
let grep = import "../grep/build.ncl" in
let pkgconf = import "../pkgconf/build.ncl" in
let make = import "../make/build.ncl" in
let toolchain = import "../toolchain/build.ncl" in
let ncurses = import "../ncurses/build.ncl" in

let version = "4.0.7" in
{
  name = "procps-ng",
  build_deps = [
    { file = "build.sh" } | Local,
    {
      url = "gs://minimal-staging-archives/procps-ng-%{version}.tar.xz",
      sha256 = "9d2021f47a4501c667862c9942a92d1953694b21d11bcd1702e83eb594e3d67d"
    } | Source,
    base-bootstrap,
    pkgconf,
    make,
    toolchain,
  ],
  runtime_deps = [
    ncurses,
  ],
  cmd = "./build.sh",
  outputs = {
    bins = { glob = "usr/bin/*" } | OutputBin,
    sbins = { glob = "usr/sbin/*" } | OutputBin,

    libs = { glob = "usr/lib/*.so*" } | OutputLib,
    ltconfigs = { glob = "usr/lib/libproc2.la" } | OutputData,
    pkgconfigs = { glob = "usr/lib/pkgconfig/*" } | OutputData,

    includes = { glob = "usr/include/libproc2/*" } | OutputData,
  },
  attrs = {
    upstream_version = version,
    license_spdx = "(GPL-2.0-only AND LGPL-2.0-only)",
  },

  tests = {
    smoketest = standaloneTest "/usr/bin/ps --version",
    # What a person types in a box (gominimal/pkgs#1841): each must read /proc
    # and print a real answer, not just exit 0.
    box_tools =
      {
        class = 'Standalone,
        test_deps = [bash-bootstrap, grep],
        cmds = [
          [
            "/bin/bash",
            "-c",
            m%"
              set -eu
              ps -p $$ -o comm= | grep -qx bash
              ps aux | grep -q '^USER'
              uptime | grep -q 'load average'
              w | grep -q 'load average'
              free | grep -q '^Mem:'
              sleep 30 & s=$!
              pgrep -x sleep | grep -qx "$s"
              kill "$s"
              top -b -n1 | grep -q '^top -'
            "%,
          ],
        ],
      } | Test,
  },
} | BuildSpec
