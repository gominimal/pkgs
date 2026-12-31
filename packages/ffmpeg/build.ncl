let { standaloneTest, Attrs, BuildSpec, Local, OutputBin, OutputData, OutputLib, Source, .. } = import "minimal.ncl" in
let base = import "../base/build.ncl" in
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
    # 45 upstream commits, unchanged and in upstream order, each fixing one
    # memory-safety CVE in a libavfilter filter. They are on FFmpeg master, not
    # in 9.1 or on release/9.1. This build has all of the filters but drawvg,
    # which needs cairo. The other CVEs of the first two batches are in filters this
    # build leaves out; build.sh checks that.
    #   CVE          commit        file
    #   2026-151018  210ba2af5399  af_tremolo
    #   2026-151019  05ce3a9da55f  f_drawgraph
    #   2026-151020  4ed89a0341ad  vf_v360
    #   2026-151021  a577ebf55e5d  vf_v360
    #   2026-151023  715069d6abe3  af_flanger
    #   2026-151024  881632cc3fbd  af_vibrato
    #   2026-151025  de6211144603  vf_stereo3d
    #   2026-151026  d7fb8b4fdc78  af_mcompand
    #   2026-151027  45d62dcfadfb  vf_drawvg
    #   2026-151028  704f413cbb60  vf_vaguedenoiser
    #   2026-151029  755c82c504e3  avf_showfreqs
    #   2026-151030  9acd76886c31  af_headphone
    #   2026-151031  011baa89389d  textutils
    #   2026-151032  247b6b1188bf  af_aecho
    #   2026-151033  24f8e5dc69c1  vf_hflip
    #   2026-151034  57a107985b6d  avf_showvolume
    #   2026-151035  b417e46f5fe2  vf_removelogo
    #   2026-151036  5f98a8ba3cb4  vf_waveform
    #   2026-151037  96d5c3c27586  vf_smartblur
    #   2026-151038  b7703db48344  vf_removegrain
    #   2026-151039  b9cdad4deff3  vf_swapuv
    #   2026-151040  139484ae0098  af_headphone
    #   2026-151041  70ff007fe1ec  vf_dctdnoiz
    #   2026-151042  8bebb7767c5f  vf_dctdnoiz
    #   2026-151043  f87a7bf531a9  af_vibrato
    #   2026-151044  723ffeeaae08  vf_histogram
    #   2026-151045  887f4aeb04ce  src_movie
    #   2026-156402  d405d5f8c830  src_avsynctest
    #   2026-156403  eac213c1f8d8  af_crossfeed
    #   2026-156404  7323bf25e958  vf_siti
    #   2026-156405  fbe56a14c9a0  af_afir
    #   2026-156406  4786b060b6ea  af_anlmdn
    #   2026-156407  db86ed61ebf2  vf_varblur
    #   2026-156410  8b4e7f848a4e  af_asoftclip
    #   2026-156411  7b79d2bb82a7  vf_deshake
    #   2026-156412  ee1a4781c2d1  vf_deshake
    #   2026-156413  f2d1d92f6617  f_segment
    #   2026-156414  c9d616f7de73  vf_morpho
    #   2026-156415  846435084de5  vf_paletteuse
    #   2026-156416  8eddd4b36fe2  vf_blurdetect
    #   2026-161862  e0dcf2dc9e83  phase_template
    #   2026-161863  0125084921c5  vf_tinterlace
    #   2026-161864  a9054435eb40  vf_yadif
    #   2026-161865  9ae1aef33624  vf_colormatrix
    #   2026-161866  b6671d0c1de8  vf_fieldhint
    { file = "cve-2026-filters.patch" } | Local,
    {
      url = "https://ffmpeg.org/releases/ffmpeg-%{version}.tar.xz",
      sha256 = "1a4d394ae63d190a526cd052eb4415c156b5c5e2df37efab41a7de0b8fde2433",
      extract = true,
      strip_prefix = "ffmpeg-%{version}",
    } | Source,
    base,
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
