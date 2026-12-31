let { standaloneTest, Attrs, BuildSpec, Local, OutputBin, Source, .. } = import "minimal.ncl" in
let base-build = import "../base-build/build.ncl" in
let go = import "../go/build.ncl" in
let toolchain = import "../toolchain/build.ncl" in

let glibc = import "../glibc/build.ncl" in

let version = "3.1.1" in
{
  name = "glow",
  build_deps = [
    { file = "build.sh" } | Local,
    {
      url = "gs://minimal-staging-archives/charmbracelet/glow/v%{version}.tar.gz",
      sha256 = "fd911d7b81962914c8ee47d0a861a3b99bd246a4acfec523b4a6169f89d92499",
      extract = true,
      strip_prefix = "glow-%{version}",
    } | Source,
    base-build,
    go,
    toolchain,
  ],
  runtime_deps = [
    glibc,
  ],

  cmd = "./build.sh",

  outputs = {
    glow = { glob = "usr/bin/glow" } | OutputBin,
  },
  attrs =
    {
      upstream_version = version,
      license_spdx = "MIT",
      source_provenance = {
        category = 'GithubRepo,
        owner = "charmbracelet",
        repo = "glow",
      },
    } | Attrs,

  tests = {
    smoketest = standaloneTest "/usr/bin/glow --version",
  },
} | BuildSpec
