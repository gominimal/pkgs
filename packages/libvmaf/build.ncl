let { standaloneTest, subsetOf, Attrs, BuildSpec, Local, OutputBin, OutputData, OutputLib, Source, .. } = import "minimal.ncl" in
let base-build = import "../base-build/build.ncl" in
let toolchain = import "../toolchain/build.ncl" in
let meson = import "../meson/build.ncl" in
let ninja = import "../ninja/build.ncl" in
let pkgconf = import "../pkgconf/build.ncl" in
let nasm = import "../nasm/build.ncl" in
let gcc-runtime = import "../gcc-runtime/build.ncl" in
let glibc = import "../glibc/build.ncl" in

let version = "3.2.1" in
{
  name = "libvmaf",
  build_deps = [
    { file = "build.sh" } | Local,
    {
      url = "https://github.com/Netflix/vmaf/archive/refs/tags/v%{version}.tar.gz",
      sha256 = "5df7386911bc15fd1ca783132528748d219768ae4fc5f8e0b61184f041648092",
      extract = true,
      strip_prefix = "vmaf-%{version}",
    } | Source,
    base-build,
    toolchain,
    meson,
    nasm,
    ninja,
    pkgconf,
  ],
  runtime_deps = [
    glibc,
    subsetOf gcc-runtime ["libgcc", "libstdcpp"],
  ],

  cmd = "./build.sh",
  outputs = {
    bins = { glob = "usr/bin/vmaf" } | OutputBin,
    libs = { glob = "usr/lib/libvmaf.so*" } | OutputLib,
    includes = { glob = "usr/include/libvmaf/**" } | OutputData,
    pkgconfig = { glob = "usr/lib/pkgconfig/*.pc" } | OutputData,
  },
  attrs =
    {
      upstream_version = version,
      license_spdx = "BSD-2-Clause-Patent",
      source_provenance = {
        category = 'GithubRepo,
        owner = "Netflix",
        repo = "vmaf",
      },
    } | Attrs,

  tests = {
    smoketest = standaloneTest "/usr/bin/vmaf --version",
  },
} | BuildSpec
