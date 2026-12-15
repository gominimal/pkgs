let { standaloneTest, Attrs, BuildSpec, Local, Needs, OutputBin, Source, .. } = import "minimal.ncl" in
let base-build = import "../base-build/build.ncl" in
let glibc = import "../glibc/build.ncl" in
let go = import "../go/build.ncl" in
let toolchain = import "../toolchain/build.ncl" in

let version = "2.16.0" in
{
  name = "golangci-lint",
  build_deps = [
    { file = "build.sh" } | Local,
    {
      url = "https://github.com/golangci/golangci-lint/archive/refs/tags/v%{version}.tar.gz",
      sha256 = "06ae7c50ba351b53dab67ea7373b8b5bde3e3ad3039bcd0c26b4a9d978ed1d8d",
      extract = true,
    } | Source,
    base-build,
    go,
    toolchain,
  ],
  runtime_deps = [
    glibc,
  ],
  needs =
    {
      dns = {},
      internet = {},
    } | Needs,

  cmd = "./build.sh",
  build_args = { include version },

  outputs = {
    golangci-lint = { glob = "usr/bin/golangci-lint" } | OutputBin,
  },

  attrs =
    {
      upstream_version = version,
      license_spdx = "GPL-3.0-only",
      source_provenance = {
        category = 'GithubRepo,
        owner = "golangci",
        repo = "golangci-lint",
      },
    } | Attrs,

  tests = {
    smoketest = standaloneTest "/usr/bin/golangci-lint --version",
  },
} | BuildSpec
