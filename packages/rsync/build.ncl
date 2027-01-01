let { standaloneTest, BuildSpec, Local, OutputBin, OutputData, Source, .. } = import "minimal.ncl" in

let version = "3.5.3" in

let base-build = import "../base-build/build.ncl" in
let gcc = import "../gcc/build.ncl" in
let make = import "../make/build.ncl" in
let toolchain = import "../toolchain/build.ncl" in
let glibc = import "../glibc/build.ncl" in
let xxhash = import "../xxhash/build.ncl" in
let openssl = import "../openssl/build.ncl" in
let acl = import "../acl/build.ncl" in
let coreutils = import "../coreutils/build.ncl" in
let lz4 = import "../lz4/build.ncl" in
let zstd = import "../zstd/build.ncl" in

{
  name = "rsync",

  build_deps = [
    { file = "build.sh" } | Local,
    {
      url = "https://github.com/RsyncProject/rsync/releases/download/v%{version}/rsync-%{version}.tar.gz",
      sha256 = "5e7bf581746e89bceb8f07ee0737e8e507ce8502a939354a24da1411c4dc8446",
      extract = true,
      strip_prefix = "rsync-%{version}",
    } | Source,
    base-build,
    toolchain,
    make,
    gcc,
    xxhash,
    openssl
  ],

  runtime_deps = [
    glibc,
    acl,
    openssl,
    coreutils,
    lz4,
    xxhash,
    zstd,
  ],

  cmd = "./build.sh",
  build_args = {
    include version,
  },

  outputs = {
    rsync = { glob = "usr/bin/rsync" } | OutputBin,
    "rsync-ssl" = { glob = "usr/bin/rsync-ssl" } | OutputBin,
    mans = { glob = "usr/share/man/**" } | OutputData,
  },

  attrs = {
    upstream_version = version,
    license_spdx = "GPL-3.0-only",
    source_provenance = {
      category = 'GithubRepo,
      owner = "RsyncProject",
      repo = "rsync",
    },
  },

  tests = {
    smoketest = standaloneTest "/usr/bin/rsync --version",
  },
} | BuildSpec
