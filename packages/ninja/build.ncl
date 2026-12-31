let { standaloneTest, subsetOf, Attrs, BuildSpec, Local, OutputBin, Source, .. } = import "minimal.ncl" in
let base-build = import "../base-build/build.ncl" in
let python-bootstrap = import "../python-bootstrap/build.ncl" in
let toolchain = import "../toolchain/build.ncl" in
let glibc = import "../glibc/build.ncl" in
let gcc-runtime = import "../gcc-runtime/build.ncl" in

let version = "1.13.2" in
{
  name = "ninja",
  build_deps = [
    { file = "build.sh" } | Local,
    {
      url = "gs://minimal-staging-archives/ninja-build/ninja/v%{version}.tar.gz",
      sha256 = "974d6b2f4eeefa25625d34da3cb36bdcebe7fbce40f4c16ac0835fd1c0cbae17",
      extract = true,
      strip_prefix = "ninja-%{version}",
    } | Source,
    base-build,
    python-bootstrap,
    toolchain,
  ],
  runtime_deps = [
    glibc,
    subsetOf gcc-runtime ["libgcc", "libstdcpp"],
  ],

  cmd = "./build.sh",
  outputs = {
    ninja = { glob = "usr/bin/ninja" } | OutputBin,
  },

  attrs =
    {
      upstream_version = version,
      license_spdx = "Apache-2.0",
      repology_project = "ninja",
      source_provenance = {
        category = 'GithubRepo,
        owner = "ninja-build",
        repo = "ninja",
      },
    } | Attrs,

  tests = {
    smoketest = standaloneTest "/usr/bin/ninja --version",
  },
} | BuildSpec
