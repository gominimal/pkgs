let { standaloneTest, Attrs, BuildSpec, Local, OutputBin, OutputData, Source, .. } = import "minimal.ncl" in
let base-build = import "../base-build/build.ncl" in
let toolchain = import "../toolchain/build.ncl" in
let make = import "../make/build.ncl" in

let glibc = import "../glibc/build.ncl" in
let file = import "../file/build.ncl" in

let version = "7.4" in
{
  name = "strace",
  build_deps = [
    { file = "build.sh" } | Local,
    {
      url = "gs://minimal-staging-archives/strace-%{version}.tar.xz",
      sha256 = "0f25f761009ddf1da342570ee30ebcda48306a30a88c3689aa99f7ee8f4ec2b4"
    } | Source,
    base-build,
    make,
    toolchain,
  ],
  runtime_deps = [
    glibc,
  ],

  cmd = "./build.sh",
  outputs = {
    strace = { glob = "usr/bin/strace" } | OutputBin,
    strace-log-merge = { glob = "usr/bin/strace-log-merge", allow_missing_interpreter = true } | OutputBin,

    mans = { glob = "usr/share/man/**" } | OutputData,
  },
  attrs =
    {
      upstream_version = version,
      license_spdx = "LGPL-2.1-or-later",
      source_provenance = {
        category = 'GithubRepo,
        owner = "strace",
        repo = "strace",
      },
    } | Attrs,

  tests = {
    smoketest = standaloneTest "/usr/bin/strace -V",
  },
} | BuildSpec
