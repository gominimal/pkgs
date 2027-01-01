let { subsetOf, BuildSpec, Local, OutputBin, OutputData, OutputLib, Source, Test, .. } = import "minimal.ncl" in
let base-build = import "../base-build/build.ncl" in
let cmake = import "../cmake/build.ncl" in
let make = import "../make/build.ncl" in
let python = import "../python/build.ncl" in
let toolchain = import "../toolchain/build.ncl" in
let glibc = import "../glibc/build.ncl" in
let gcc-runtime = import "../gcc-runtime/build.ncl" in

let version = "5.5.0" in
{
  name = "z3",

  build_deps = [
    { file = "build.sh" } | Local,
    {
      url = "https://github.com/Z3Prover/z3/archive/refs/tags/z3-%{version}.tar.gz",
      sha256 = "9de78863789c12a2ff50e6498634aee51590b022593cddbf03c5b645c53c9ff2",
      extract = true,
      strip_prefix = "z3-z3-%{version}",
    } | Source,
    base-build,
    cmake,
    make,
    python,
    toolchain,
  ],

  runtime_deps = [
    glibc,
    subsetOf gcc-runtime ["libgcc", "libstdcpp"],
  ],

  cmd = "./build.sh",

  outputs = {
    bins = { glob = "usr/bin/z3" } | OutputBin,
    libs = { glob = "usr/lib/libz3.so*" } | OutputLib,
    includes = { glob = "usr/include/**" } | OutputData,
    pkgconfig = { glob = "usr/lib/pkgconfig/z3.pc" } | OutputData,
    cmake_data = { glob = "usr/lib/cmake/z3/**" } | OutputData,
  },

  attrs = {
    upstream_version = version,
    license_spdx = "MIT",
    source_provenance = {
      category = 'GithubRepo,
      owner = "Z3Prover",
      repo = "z3",
    },
    build_cost_multiple = 3,
  },

  tests = {
    version_check =
      {
        class = 'Standalone,
        test_deps = [],
        cmds = [["z3", "--version"]],
      } | Test,
  },
} | BuildSpec
