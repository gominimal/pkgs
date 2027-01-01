let { standaloneTest, Attrs, BuildSpec, Local, Needs, OutputBin, OutputData, Source, .. } = import "minimal.ncl" in
let base-build = import "../base-build/build.ncl" in
let bun = import "../bun/build.ncl" in
let git = import "../git/build.ncl" in
let glibc = import "../glibc/build.ncl" in
let make = import "../make/build.ncl" in
let nasm = import "../nasm/build.ncl" in
let ripgrep = import "../ripgrep/build.ncl" in
let toolchain = import "../toolchain/build.ncl" in
let zig = import "../zig/build.ncl" in

let version = "2.7.0" in
# The terminal UI's native library, libopentui.so, is built here instead of
# taken prebuilt from npm (gominimal/pkgs#2052). It must be the @opentui/core
# version opencode's bun.lock names; build.sh fails on any other.
let opentui_version = "0.9.18" in
# OpenTUI links a small FFmpeg into that library: the MP4 demuxer and the H.264
# and AAC decoders. Upstream pins 9.0.2; this is the newest release of the same
# series, for its fixes in those parts.
let ffmpeg_version = "9.0.3" in
let zlib_version = "1.4" in
{
  name = "opencode-cli",
  build_deps = [
    { file = "build.sh" } | Local,
    {
      url = "https://github.com/anomalyco/opencode/archive/refs/tags/v%{version}.tar.gz",
      sha256 = "80e40681572056ebcd9e2edd1b28723935b49781c58af0b6734e77730503e344",
    } | Source,
    {
      url = "https://github.com/anomalyco/opentui/archive/refs/tags/v%{opentui_version}.tar.gz",
      sha256 = "3bc32f384a5e7affa4e28dae1f9839424141ca490fb49a8d63776657ed15c84b",
    } | Source,
    {
      url = "https://ffmpeg.org/releases/ffmpeg-%{ffmpeg_version}.tar.xz",
      sha256 = "ca9648b3add91f598ae8fecdddc18d8e58adc210efff22fd14a3ed39664aa7da",
    } | Source,
    {
      url = "gs://minimal-staging-archives/zlib-%{zlib_version}.tar.gz",
      sha256 = "02dd159783677a749c04adbdd02b55b8a2bcc7e054f51b76b549199a916ad584",
    } | Source,
    base-build,
    bun,
    make,
    nasm,
    toolchain,
    zig,
  ],

  runtime_deps = [
    glibc,
    git,
    ripgrep,
  ],

  needs =
    {
      dns = {},
      internet = {},
    } | Needs,

  cmd = "./build.sh",
  build_args = {
    include version,
    include opentui_version,
    include ffmpeg_version,
    include zlib_version,
  },

  outputs = {
    opencode = { glob = "usr/bin/opencode" } | OutputBin,
    licenses = { glob = "usr/share/licenses/opencode-cli/**" } | OutputData,
  },

  attrs =
    {
      upstream_version = version,
      # MIT is opencode and OpenTUI; the rest is linked into libopentui.so: FFmpeg
      # (LGPL), libwebp (BSD), zlib, wuffs (Apache) and LLVM's C++ runtime.
      license_spdx = "MIT AND LGPL-2.1-or-later AND BSD-3-Clause AND Zlib AND Apache-2.0 AND Apache-2.0 WITH LLVM-exception",
      build_cost_multiple = 3,
      source_provenance = {
        category = 'GithubRepo,
        owner = "anomalyco",
        repo = "opencode",
      },
      env_dir_mappings = [
        { read_only = false, path = "~/.local/share/opencode", class = 'State },
        { read_only = false, path = "~/.config/opencode", class = 'State },
      ],
    } | Attrs,

  tests = {
    smoketest = standaloneTest "/bin/opencode --version",
  },
} | BuildSpec
