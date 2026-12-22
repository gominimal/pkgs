let { standaloneTest, subsetOf, Attrs, BuildSpec, Local, OutputBin, OutputData, OutputLib, Source, .. } = import "minimal.ncl" in
let base-build = import "../base-build/build.ncl" in
let toolchain = import "../toolchain/build.ncl" in
let meson = import "../meson/build.ncl" in
let ninja = import "../ninja/build.ncl" in
let pkgconf = import "../pkgconf/build.ncl" in

let glib = import "../glib/build.ncl" in
let expat = import "../expat/build.ncl" in
let libjpeg-turbo = import "../libjpeg-turbo/build.ncl" in
let libpng = import "../libpng/build.ncl" in
let libwebp = import "../libwebp/build.ncl" in
let lcms2 = import "../lcms2/build.ncl" in
let zlib = import "../zlib/build.ncl" in
let glibc = import "../glibc/build.ncl" in
let gcc-runtime = import "../gcc-runtime/build.ncl" in

let version = "8.19.0" in
{
  name = "libvips",
  build_deps = [
    { file = "build.sh" } | Local,
    {
      url = "https://github.com/libvips/libvips/releases/download/v%{version}/vips-%{version}.tar.xz",
      sha256 = "a2eb91459bd12bbe25c5a76e186efb410f56291bec4b8939a40f80228c153464",
      extract = true,
      strip_prefix = "vips-%{version}",
    } | Source,
    base-build,
    toolchain,
    meson,
    ninja,
    pkgconf,
  ],
  runtime_deps = [
    glib,
    expat,
    libjpeg-turbo,
    libpng,
    libwebp,
    lcms2,
    zlib,
    glibc,
    subsetOf gcc-runtime ["libgcc", "libstdcpp"],
  ],

  cmd = "./build.sh",

  outputs = {
    bins = { glob = "usr/bin/vips*" } | OutputBin,
    libs = { glob = "usr/lib/libvips*.so*" } | OutputLib,
    includes = { glob = "usr/include/**" } | OutputData,
    pkgconfig = { glob = "usr/lib/pkgconfig/*.pc" } | OutputData,
  },

  attrs =
    {
      upstream_version = version,
      license_spdx = "LGPL-2.1-or-later",
      source_provenance = {
        category = 'GithubRepo,
        owner = "libvips",
        repo = "libvips",
      },
    } | Attrs,

  tests = {
    smoketest = standaloneTest "/usr/bin/vips --version",
  },
} | BuildSpec
