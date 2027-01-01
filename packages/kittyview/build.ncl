let { standaloneTest, subsetOf, Attrs, BuildSpec, Local, OutputBin, Source, .. } = import "minimal.ncl" in
let base-build = import "../base-build/build.ncl" in
let gcc-runtime = import "../gcc-runtime/build.ncl" in
let rust = import "../rust/build.ncl" in
let toolchain = import "../toolchain/build.ncl" in
let glibc = import "../glibc/build.ncl" in

let version = "0.1.7" in
{
  name = "kittyview",
  build_deps = [
    { file = "build.sh" } | Local,
    {
      url = "https://github.com/gominimal/kittyview/archive/refs/tags/v%{version}.tar.gz",
      sha256 = "a28bb00c41d9401687bf1ffb93b64b01cd8b39b51c7a38f510ff3e1a29a0c20d",
      extract = true,
      strip_prefix = "kittyview-%{version}",
    } | Source,
    base-build,
    rust,
    toolchain,
  ],

  runtime_deps = [
    glibc,
    subsetOf gcc-runtime ["libgcc"],
  ],

  cmd = "./build.sh",

  outputs = {
    kittyview = { glob = "usr/bin/kittyview" } | OutputBin,
  },

  attrs =
    {
      upstream_version = version,
      license_spdx = "Apache-2.0",
      source_provenance = {
        category = 'GithubRepo,
        owner = "gominimal",
        repo = "kittyview",
      },
    } | Attrs,

  tests = {
    smoketest = standaloneTest "/usr/bin/kittyview --version",
  },
} | BuildSpec
