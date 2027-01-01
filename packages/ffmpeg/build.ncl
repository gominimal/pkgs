let { standaloneTest, Attrs, BuildSpec, Local, OutputBin, OutputData, OutputLib, Source, .. } = import "minimal.ncl" in
let base-build = import "../base-build/build.ncl" in
let make = import "../make/build.ncl" in
let patch = import "../patch/build.ncl" in
let pkgconf = import "../pkgconf/build.ncl" in
let toolchain = import "../toolchain/build.ncl" in
let dav1d = import "../dav1d/build.ncl" in
let fontconfig = import "../fontconfig/build.ncl" in
let freetype = import "../freetype/build.ncl" in
let fribidi = import "../fribidi/build.ncl" in
let harfbuzz = import "../harfbuzz/build.ncl" in
let libass = import "../libass/build.ncl" in
let libaom = import "../libaom/build.ncl" in
let libopus = import "../libopus/build.ncl" in
let libsvtav1 = import "../libsvtav1/build.ncl" in
let libvmaf = import "../libvmaf/build.ncl" in
let libvpx = import "../libvpx/build.ncl" in
let libx264 = import "../libx264/build.ncl" in
let libx265 = import "../libx265/build.ncl" in
let openssl = import "../openssl/build.ncl" in
let xz = import "../xz/build.ncl" in
let zlib = import "../zlib/build.ncl" in

let version = "9.1" in
{
  name = "ffmpeg",
  build_deps = [
    { file = "build.sh" } | Local,
    # 45 upstream commits, unchanged, each fixing one memory-safety CVE in a
    # libavfilter filter we build: CVE-2026-151018 to 151045 (not 151022),
    # 156402 to 156407, 156410 to 156416, 161862 to 161866. They are on FFmpeg
    # master, not in 9.1. The other CVEs of the first two batches are in filters
    # this build leaves out; build.sh checks that.
    { file = "cve-2026-filters.patch" } | Local,
    {
      url = "https://ffmpeg.org/releases/ffmpeg-%{version}.tar.xz",
      sha256 = "1a4d394ae63d190a526cd052eb4415c156b5c5e2df37efab41a7de0b8fde2433",
      extract = true,
      strip_prefix = "ffmpeg-%{version}",
    } | Source,
    base-build,
    make,
    patch,
    pkgconf,
    toolchain,
  ],
  runtime_deps = [
    dav1d,
    fontconfig,
    freetype,
    fribidi,
    harfbuzz,
    libass,
    libaom,
    libopus,
    libsvtav1,
    libvmaf,
    libvpx,
    libx264,
    libx265,
    openssl,
    xz,
    zlib,
  ],

  cmd = "./build.sh",
  outputs = {
    ffmpeg = { glob = "usr/bin/ffmpeg" } | OutputBin,
    ffprobe = { glob = "usr/bin/ffprobe" } | OutputBin,
    libs = { glob = "usr/lib/lib*.so*" } | OutputLib,

    pkgconfigs = { glob = "usr/lib/pkgconfig/**" } | OutputData,
    includes = { glob = "usr/include/**" } | OutputData,
  },

  attrs =
    {
      upstream_version = version,
      # What configure reports for these flags: `--enable-gpl --enable-version3`
      # and nothing nonfree gives "GPL version 3 or later" (build.sh checks it).
      # libfdk-aac is deliberately NOT linked: it is on FFmpeg's
      # EXTERNAL_LIBRARY_NONFREE_LIST (the FDK AAC license is GPL-incompatible),
      # and with it configure reports "nonfree and unredistributable", which is
      # what this package shipped until #1110. AAC encoding uses FFmpeg's
      # native `aac` encoder.
      license_spdx = "GPL-3.0-or-later",
      repology_project = "ffmpeg",
      source_provenance = {
        category = 'GithubRepo,
        owner = "FFmpeg",
        repo = "FFmpeg",
      },
      build_cost_multiple = 2,
    } | Attrs,

  tests = {
    smoketest = standaloneTest "/usr/bin/ffmpeg -version",
  },
} | BuildSpec
