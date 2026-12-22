let { standaloneTest, Attrs, BuildSpec, Local, Needs, OutputBin, Source, .. } = import "minimal.ncl" in
let base-build = import "../base-build/build.ncl" in
let glibc = import "../glibc/build.ncl" in
let go = import "../go/build.ncl" in
let toolchain = import "../toolchain/build.ncl" in

let version = "0.25.0" in
{
  name = "gopls",
  build_deps = [
    { file = "build.sh" } | Local,
    {
      url = "https://github.com/golang/tools/archive/refs/tags/gopls/v%{version}.tar.gz",
      sha256 = "088e0a4abd3a07eaa675e5ef12443781178bb58262545cbb9557d9e0b3aa6477",
      extract = true,
      strip_prefix = "tools-gopls-v%{version}",
    } | Source,
    base-build,
    toolchain,
  ],
  runtime_deps = [
    glibc,
    go,
  ],
  needs =
    {
      dns = {},
      internet = {},
    } | Needs,

  cmd = "./build.sh",

  outputs = {
    gopls = { glob = "usr/bin/gopls" } | OutputBin,
  },

  attrs =
    {
      upstream_version = version,
      license_spdx = "BSD-3-Clause",
      source_provenance = {
        category = 'GithubRepo,
        owner = "golang",
        repo = "tools",
      },
    } | Attrs,

  tests = {
    smoketest = standaloneTest "/usr/bin/gopls version",
  },
} | BuildSpec
