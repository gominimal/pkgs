let { standaloneTest, Attrs, BuildSpec, Local, OutputBin, Source, .. } = import "minimal.ncl" in
let base-build = import "../base-build/build.ncl" in
let go = import "../go/build.ncl" in
let toolchain = import "../toolchain/build.ncl" in

let glibc = import "../glibc/build.ncl" in

let version = "3.1.0" in
{
  name = "glow",
  build_deps = [
    { file = "build.sh" } | Local,
    {
      url = "gs://minimal-staging-archives/charmbracelet/glow/v%{version}.tar.gz",
      sha256 = "84e681f919fdbc0d004d4b8bf04bf9ea270de849763f324220264f97ce98e4d6",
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
