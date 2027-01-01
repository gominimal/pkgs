let { standaloneTest, BuildSpec, Local, OutputBin, OutputData, OutputLib, Source, .. } = import "minimal.ncl" in

let version = "0.8.4" in

let base-build = import "../base-build/build.ncl" in
let gcc = import "../gcc/build.ncl" in
let make = import "../make/build.ncl" in
let toolchain = import "../toolchain/build.ncl" in
let glibc = import "../glibc/build.ncl" in

{
  name = "xxhash",

  build_deps = [
    { file = "build.sh" } | Local,
    {
      url = "https://github.com/Cyan4973/xxHash/archive/refs/tags/v%{version}.tar.gz",
      sha256 = "5738270935e7c3d38a79b3adf7c9692566ce7895a25f67de43ad52ab504acd32",
      extract = true,
      strip_prefix = "xxHash-%{version}",
    } | Source,
    base-build,
    toolchain,
    make,
    gcc
  ],

  runtime_deps = [
    glibc
  ],

  cmd = "./build.sh",
  build_args = {
    include version,
  },

  outputs = {
    xxhsum = { glob = "usr/bin/xxhsum" } | OutputBin,
    xxh3sum = { glob = "usr/bin/xxh3sum" } | OutputBin,
    xxh64sum = { glob = "usr/bin/xxh64sum" } | OutputBin,
    xxh32sum = { glob = "usr/bin/xxh32sum" } | OutputBin,
    xxh128sum = { glob = "usr/bin/xxh128sum" } | OutputBin,
    libs = { glob = "usr/lib/{*.so*,*.a*}" } | OutputLib,
    headers = { glob = "usr/include/**" } | OutputData,
    pkgconfigs = { glob = "usr/lib/pkgconfig/**" } | OutputData,
    mans = { glob = "usr/share/man/**" } | OutputData,
  },

  attrs = {
    upstream_version = version,
    license_spdx = "BSD-2-Clause",
    source_provenance = {
      category = 'GithubRepo,
      owner = "Cyan4973",
      repo = "xxHash",
    },
  },

  tests = {
    smoketest = standaloneTest "/usr/bin/xxhsum --version",
  },
} | BuildSpec
