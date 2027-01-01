# Imported from Wolfi `lerna` by `pkgmgr import-wolfi` (node build),
# with outputs refined from a verified `minimal package` build.
let { standaloneTest, subsetOf, Attrs, BuildSpec, Local, Needs, OutputBin, OutputData, .. } = import "minimal.ncl" in
let base-build = import "../base-build/build.ncl" in
let node-lts = import "../node-lts/build.ncl" in
let patch = import "../patch/build.ncl" in
let coreutils = import "../coreutils/build.ncl" in
let version = "10.1.3" in
{
  name = "lerna",
  build_deps = [
    { file = "build.sh" } | Local,
    { file = "package.json" } | Local,
    { file = "package-lock.json" } | Local,
    { file = "pacote-tar-8.patch" } | Local,
    { file = "check-archives.mjs" } | Local,
    base-build,
    node-lts,
    patch,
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
    lerna = { glob = "usr/bin/lerna" } | OutputBin,
    libexec = { glob = "usr/libexec/lerna/**", allow_executable = true } | OutputData,
  },
  attrs =
    {
      upstream_version = version,
      license_spdx = "MIT",
    } | Attrs,

  tests = {
    smoketest = standaloneTest "/usr/bin/lerna --version",
  },
} | BuildSpec
