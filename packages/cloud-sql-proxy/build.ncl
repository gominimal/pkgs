let { standaloneTest, Attrs, BuildSpec, Local, Needs, OutputBin, Source, .. } = import "minimal.ncl" in
let base-build = import "../base-build/build.ncl" in
let go = import "../go/build.ncl" in
let toolchain = import "../toolchain/build.ncl" in
let glibc = import "../glibc/build.ncl" in

let version = "2.28.4" in
{
  name = "cloud-sql-proxy",
  build_deps = [
    # Not "build.sh": the upstream tarball ships its own build.sh at the top level,
    # and the two collide when the sandbox links the build inputs together.
    { file = "minimal-build.sh" } | Local,
    {
      url = "https://github.com/GoogleCloudPlatform/cloud-sql-proxy/archive/refs/tags/v%{version}.tar.gz",
      sha256 = "95c522af4f71ab29483b7c27d02e762b47ce2a97315369afd885537bbbc639d2",
      extract = true,
      strip_prefix = "cloud-sql-proxy-%{version}",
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

  runtime_deps = [
    glibc,
  ],

  cmd = "./minimal-build.sh",
  build_args = {
    include version,
  },

  outputs = {
    cloud-sql-proxy = { glob = "usr/bin/cloud-sql-proxy" } | OutputBin,
  },

  attrs =
    {
      upstream_version = version,
      license_spdx = "Apache-2.0",
      source_provenance = {
        category = 'GithubRepo,
        owner = "GoogleCloudPlatform",
        repo = "cloud-sql-proxy",
      },
    } | Attrs,

  tests = {
    smoketest = standaloneTest "/usr/bin/cloud-sql-proxy --version",
  },
} | BuildSpec
