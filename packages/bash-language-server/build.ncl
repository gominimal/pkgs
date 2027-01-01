let { standaloneTest, subsetOf, Attrs, BuildSpec, Local, Needs, OutputBin, OutputData, .. } = import "minimal.ncl" in
let base-build = import "../base-build/build.ncl" in
let coreutils = import "../coreutils/build.ncl" in
let node-lts = import "../node-lts/build.ncl" in
let patch = import "../patch/build.ncl" in

let version = "5.8.1" in
{
  name = "bash-language-server",
  build_deps = [
    { file = "build.sh" } | Local,
    { file = "package.json" } | Local,
    { file = "package-lock.json" } | Local,
    { file = "zod-4.patch" } | Local,
    { file = "check-config.mjs" } | Local,
    base-build,
    node-lts,
    patch,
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
    bash-language-server = { glob = "usr/bin/bash-language-server" } | OutputBin,
    libexec = { glob = "usr/libexec/bash-language-server/**", allow_executable = true } | OutputData,
  },

  attrs =
    {
      upstream_version = version,
      license_spdx = "MIT",
    } | Attrs,

  tests = {
    smoketest = standaloneTest "/usr/bin/bash-language-server --version",
  },
} | BuildSpec
