# Imported from Wolfi `eslint` by `pkgmgr import-wolfi` (node build),
# with outputs refined from a verified `minimal package` build.
let { standaloneTest, subsetOf, Attrs, BuildSpec, Local, Needs, OutputBin, OutputData, .. } = import "minimal.ncl" in
let base-build = import "../base-build/build.ncl" in
let node-lts = import "../node-lts/build.ncl" in
let coreutils = import "../coreutils/build.ncl" in
let version = "10.17.0" in
{
  name = "eslint",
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
    eslint = { glob = "usr/bin/eslint" } | OutputBin,
    libexec = { glob = "usr/libexec/eslint/**", allow_executable = true } | OutputData,
  },
  attrs =
    {
      upstream_version = version,
      license_spdx = "MIT",
    } | Attrs,

  tests = {
    smoketest = standaloneTest "/usr/bin/eslint --version",
  },
} | BuildSpec
