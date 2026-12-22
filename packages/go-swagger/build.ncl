# Auto-bootstrapped from https://github.com/go-swagger/go-swagger by `pkgmgr import github` (go build).
let { standaloneTest, Attrs, BuildSpec, Local, Needs, OutputBin, Source, .. } = import "minimal.ncl" in
let base-build = import "../base-build/build.ncl" in
let go = import "../go/build.ncl" in
let toolchain = import "../toolchain/build.ncl" in
let glibc = import "../glibc/build.ncl" in
let version = "0.38.0" in
{
  name = "go-swagger",
  build_deps = [
    { file = "build.sh" } | Local,
    {
      url = "https://github.com/go-swagger/go-swagger/archive/refs/tags/v%{version}.tar.gz",
      sha256 = "718a70a56931f3eb430de8daa903a31528fbbb7d9aacfcc8e9d803028785f905",
      extract = true,
      strip_prefix = "go-swagger-%{version}",
    } | Source,
    base-build,
    go,
    toolchain,
  ],
  needs =
    {
      dns = {},
      internet = {},
    } | Needs,
  cmd = "./build.sh",
  outputs = {
    go-swagger = { glob = "usr/bin/swagger" } | OutputBin,
  },
  runtime_deps = [glibc],
  attrs =
    {
      upstream_version = version,
      source_provenance = { category = 'GithubRepo, owner = "go-swagger", repo = "go-swagger" },
      license_spdx = "Apache-2.0",
    } | Attrs,

  tests = {
    smoketest = standaloneTest "/usr/bin/swagger version",
  },
} | BuildSpec
