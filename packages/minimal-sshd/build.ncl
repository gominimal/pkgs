let { standaloneTest, Attrs, BuildSpec, Local, Needs, OutputBin, .. } = import "minimal.ncl" in
let base-build = import "../base-build/build.ncl" in
let go = import "../go/build.ncl" in
let toolchain = import "../toolchain/build.ncl" in

{
  name = "minimal-sshd",
  build_deps = [
    { file = "build.sh" } | Local,
    { file = "main.go" } | Local,
    { file = "go.mod" } | Local,
    base-build,
    go,
    toolchain,
  ],

  needs =
    {
      dns = {},
      internet = {},
    } | Needs,

  attrs =
    {
      # Internal package: built from Go sources in this repo (Apache-2.0).
      license_spdx = "Apache-2.0",
    } | Attrs,

  cmd = "./build.sh",

  outputs = {
    minimal-sshd = { glob = "usr/bin/minimal-sshd" } | OutputBin,
  },

  tests = {
    smoketest = standaloneTest "/bin/minimal-sshd --help",
  },
} | BuildSpec
