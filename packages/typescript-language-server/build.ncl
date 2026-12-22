let { standaloneTest, subsetOf, Attrs, BuildSpec, Local, Needs, OutputBin, OutputData, .. } = import "minimal.ncl" in
let base-build = import "../base-build/build.ncl" in
let coreutils = import "../coreutils/build.ncl" in
let node-lts = import "../node-lts/build.ncl" in

let version = "6.1.0" in
{
  name = "typescript-language-server",
  build_deps = [
    { file = "build.sh" } | Local,
    { file = "package.json" } | Local,
    { file = "package-lock.json" } | Local,
    base-build,
    node-lts,
  ],
  runtime_deps = [
    coreutils,
    subsetOf node-lts ["node"],
  ],
  needs =
    {
      dns = {},
      internet = {},
    } | Needs,

  cmd = "./build.sh",
  build_args = {
    include version,
  },

  outputs = {
    typescript-language-server = { glob = "usr/bin/typescript-language-server" } | OutputBin,
    tsserver = { glob = "usr/bin/tsserver" } | OutputBin,
    libexec = { glob = "usr/libexec/typescript-language-server/**", allow_executable = true } | OutputData,
  },

  attrs =
    {
      upstream_version = version,
      license_spdx = "Apache-2.0",
    } | Attrs,

  tests = {
    smoketest = standaloneTest "/usr/bin/typescript-language-server --version",
  },
} | BuildSpec
