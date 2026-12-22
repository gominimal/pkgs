let { standaloneTest, subsetOf, Attrs, BuildSpec, Local, OutputBin, OutputData, Source, .. } = import "minimal.ncl" in
let base-build = import "../base-build/build.ncl" in
let make = import "../make/build.ncl" in
let toolchain = import "../toolchain/build.ncl" in

let bzip2 = import "../bzip2/build.ncl" in
let curl = import "../curl/build.ncl" in
let expat = import "../expat/build.ncl" in
let gcc-runtime = import "../gcc-runtime/build.ncl" in
let glibc = import "../glibc/build.ncl" in
let libuv = import "../libuv/build.ncl" in
let openssl = import "../openssl/build.ncl" in
let xz = import "../xz/build.ncl" in
let zlib = import "../zlib/build.ncl" in
let zstd = import "../zstd/build.ncl" in

let version = "4.5.2" in
{
  name = "cmake",
  build_deps = [
    {
      url = "gs://minimal-staging-archives/Kitware/CMake/v%{version}.tar.gz",
      sha256 = "a507fbbcf88599f96e6f3469abde560e4c5790219ac45fb697fe4be8cf6bb87e",
      extract = true,
      strip_prefix = "CMake-%{version}",
    } | Source,
    { file = "build.sh" } | Local,
    base-build,
    make,
    toolchain,
  ],
  runtime_deps = [
    bzip2,
    curl,
    expat,
    glibc,
    subsetOf gcc-runtime ["libgcc", "libstdcpp"],
    libuv,
    openssl,
    xz,
    zlib,
    zstd,
  ],

  cmd = "./build.sh",
  outputs = {
    cmake = { glob = "usr/bin/cmake" } | OutputBin,
    cpack = { glob = "usr/bin/cpack" } | OutputBin,
    ctest = { glob = "usr/bin/ctest" } | OutputBin,

    cmake_data = { glob = "usr/share/cmake-*/**" } | OutputData,

    aclocals = { glob = "usr/share/aclocal/*" } | OutputData,
    completions = { glob = "usr/share/bash-completion/**/*" } | OutputData,
  },

  attrs =
    {
      upstream_version = version,
      license_spdx = "BSD-3-Clause",
      repology_project = "cmake",
      source_provenance = {
        category = 'GithubRepo,
        owner = "Kitware",
        repo = "CMake",
        releases = 'TagBased {},
      },
      build_cost_multiple = 2,
    } | Attrs,

  tests = {
    smoketest = standaloneTest "/usr/bin/cmake --version",
  },
} | BuildSpec
