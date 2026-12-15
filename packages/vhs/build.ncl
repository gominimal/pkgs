let { standaloneTest, Attrs, BuildSpec, Local, Needs, OutputBin, Source, .. } = import "minimal.ncl" in
let base-build = import "../base-build/build.ncl" in
let go = import "../go/build.ncl" in
let toolchain = import "../toolchain/build.ncl" in
let glibc = import "../glibc/build.ncl" in
let version = "0.12.2" in
{
  name = "vhs",
  build_deps = [
    { file = "build.sh" } | Local,
    {
      url = "https://github.com/charmbracelet/vhs/archive/refs/tags/v%{version}.tar.gz",
      sha256 = "cbf313d96e0a727c0ac72159cb3a976802ea62db584fdf98e85c6d8fd4f74e4e",
      extract = true,
      strip_prefix = "vhs-%{version}",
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
    vhs = { glob = "usr/bin/vhs" } | OutputBin,
  },
  runtime_deps = [glibc],
  attrs =
    {
      upstream_version = version,
      source_provenance = { category = 'GithubRepo, owner = "charmbracelet", repo = "vhs" },
      license_spdx = "MIT",
    } | Attrs,

  tests = {
    smoketest = standaloneTest "/usr/bin/vhs --version",
  },
} | BuildSpec
