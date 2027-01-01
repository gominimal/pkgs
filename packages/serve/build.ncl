# Imported from Wolfi `serve` by `pkgmgr import-wolfi` (node build),
# with outputs refined from a verified `minimal package` build.
let { subsetOf, Attrs, BuildSpec, Local, Needs, OutputBin, OutputData, Test, .. } = import "minimal.ncl" in
let base-build = import "../base-build/build.ncl" in
let bash-bootstrap = import "../bash-bootstrap/build.ncl" in
let node-lts = import "../node-lts/build.ncl" in
let coreutils = import "../coreutils/build.ncl" in
let version = "14.2.8" in
{
  name = "serve",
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
    serve = { glob = "usr/bin/serve" } | OutputBin,
    libexec = { glob = "usr/libexec/serve/**", allow_executable = true } | OutputData,
  },
  attrs =
    {
      upstream_version = version,
      license_spdx = "MIT",
    } | Attrs,

  tests = {
    smoketest =
      {
        class = 'Standalone,
        test_deps = [bash-bootstrap],
        cmds = [["/bin/bash", "-c", "/usr/bin/serve --version"]],
      } | Test,
  },
} | BuildSpec
