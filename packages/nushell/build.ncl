let { standaloneTest, subsetOf, Attrs, BuildSpec, Local, OutputBin, Source, .. } = import "minimal.ncl" in
let base-build = import "../base-build/build.ncl" in
let detbuild = import "../detbuild/build.ncl" in
let rust = import "../rust/build.ncl" in
let toolchain = import "../toolchain/build.ncl" in

let gcc-runtime = import "../gcc-runtime/build.ncl" in
let glibc = import "../glibc/build.ncl" in
let zlib = import "../zlib/build.ncl" in
let openssl = import "../openssl/build.ncl" in

let version = "0.118.0" in
{
  name = "nushell",
  build_deps = [
    { file = "build.sh" } | Local,
    {
      url = "gs://minimal-staging-archives/nushell/nushell/%{version}.tar.gz",
      sha256 = "0f9513a044e75503b6b34302f12812886d95d260febd4e0c2bbff0060bfb544b",
      extract = true,
      strip_prefix = "nushell-%{version}",
    } | Source,
    base-build,
    detbuild,
    rust,
    toolchain,
    openssl,
  ],

  runtime_deps = [
    glibc,
    subsetOf gcc-runtime ["libgcc"],
    openssl,
    zlib, # usr/bin/nu NEEDs libz.so.1
  ],

  cmd = "./build.sh",

  outputs = {
    nu = { glob = "usr/bin/nu" } | OutputBin,
  },
  attrs =
    {
      upstream_version = version,
      license_spdx = "MIT",
      source_provenance = {
        category = 'GithubRepo,
        owner = "nushell",
        repo = "nushell",
      },
      build_cost_multiple = 2,
    } | Attrs,

  tests = {
    smoketest = standaloneTest "/usr/bin/nu --version",
  },
} | BuildSpec
