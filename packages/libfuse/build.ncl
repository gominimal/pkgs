let { standaloneTest, subsetOf, Attrs, BuildSpec, Local, OutputBin, OutputData, OutputLib, Source, .. } = import "minimal.ncl" in
let gcc-runtime = import "../gcc-runtime/build.ncl" in
let base-build = import "../base-build/build.ncl" in
let toolchain = import "../toolchain/build.ncl" in
let make = import "../make/build.ncl" in
let ninja = import "../ninja/build.ncl" in
let meson = import "../meson/build.ncl" in

let glibc = import "../glibc/build.ncl" in

let version = "3.18.3" in
{
  name = "libfuse",
  build_deps = [
    { file = "build.sh" } | Local,
    {
      url = "gs://minimal-staging-archives/libfuse/libfuse/fuse-%{version}.tar.gz",
      sha256 = "bcd19582c5e30f7fe45dd86a5540e998590aa01903afc7ebcbeea6c8ac5421ee",
      extract = true,
      strip_prefix = "fuse-%{version}",
    } | Source,
    base-build,
    toolchain,
    make,
    ninja,
    meson,
  ],
  runtime_deps = [
    # glibc dlopens libgcc_s.so.1 to unwind on pthread_cancel and aborts without it.
    # A dlopen is not DT_NEEDED, so missing-runtime_deps can't see it.
    subsetOf gcc-runtime ["libgcc"],
    glibc,
  ],

  cmd = "./build.sh",
  outputs = {
    fusermount3 = { glob = "usr/bin/fusermount3" } | OutputBin,
    sbins = { glob = "usr/sbin/**" } | OutputBin,

    libfuse = { glob = "usr/lib/libfuse3*.so*" } | OutputLib,

    includes = { glob = "usr/include/fuse3/**" } | OutputData,
    pkgconfigs = { glob = "usr/lib/pkgconfig/*.pc" } | OutputData,
    mans = { glob = "usr/share/man/**" } | OutputData,
  },

  attrs =
    {
      upstream_version = version,
      license_spdx = "LGPL-2.1-only AND GPL-2.0-only",
      repology_project = "libfuse",
      source_provenance = {
        category = 'GithubRepo,
        owner = "libfuse",
        repo = "libfuse",
      },
    } | Attrs,

  tests = {
    smoketest = standaloneTest "/usr/bin/fusermount3 --version",
  },
} | BuildSpec
