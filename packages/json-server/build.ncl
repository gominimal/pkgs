# Imported from Wolfi `json-server` by `pkgmgr import-wolfi` (node build),
# with outputs refined from a verified `minimal package` build.
let { standaloneTest, subsetOf, Attrs, BuildSpec, Local, Needs, OutputBin, OutputData, .. } = import "minimal.ncl" in
let base-build = import "../base-build/build.ncl" in
let node-lts = import "../node-lts/build.ncl" in
let coreutils = import "../coreutils/build.ncl" in
let version = "0.17.4" in
{
  name = "json-server",
  build_deps = [
    { file = "build.sh" } | Local,
    { file = "package.json" } | Local,
    { file = "package-lock.json" } | Local,
    base-build,
    node-lts,
  ],
  runtime_deps = [coreutils, subsetOf node-lts ["node"]],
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
    json-server = { glob = "usr/bin/json-server" } | OutputBin,
    libexec = { glob = "usr/libexec/json-server/**", allow_executable = true } | OutputData,
  },
  attrs =
    {
      upstream_version = version,
      license_spdx = "MIT",
    } | Attrs,

  tests = {
    smoketest = standaloneTest "/usr/bin/json-server --version",
  },
} | BuildSpec
