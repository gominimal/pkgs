let { standaloneTest, Attrs, BuildSpec, Local, OutputBin, OutputData, Source, .. } = import "minimal.ncl" in
let base-build = import "../base-build/build.ncl" in
let toolchain = import "../toolchain/build.ncl" in
let m4 = import "../m4/build.ncl" in
let make = import "../make/build.ncl" in
let perl = import "../perl/build.ncl" in
let bison = import "../bison/build.ncl" in
let autoconf = import "../autoconf/build.ncl" in
let automake = import "../automake/build.ncl" in
let pkgconf = import "../pkgconf/build.ncl" in

let ncurses = import "../ncurses/build.ncl" in
let libevent = import "../libevent/build.ncl" in
let glibc = import "../glibc/build.ncl" in

let version = "3.8" in
{
  name = "tmux",
  build_deps = [
    { file = "build.sh" } | Local,
    {
      url = "gs://minimal-staging-archives/tmux/tmux/%{version}.tar.gz",
      sha256 = "f873f9379c9cf30d3d66b642a955118c4fbb0019d046d13e6012340811e5dcb7",
      extract = true,
      strip_prefix = "tmux-%{version}",
    } | Source,
    base-build,
    toolchain,
    m4,
    make,
    perl,
    bison,
    autoconf,
    automake,
    pkgconf,
  ],
  runtime_deps = [
    glibc,
    ncurses,
    libevent,
  ],

  cmd = "./build.sh",
  build_args = {
    include version,
  },

  outputs = {
    tmux = { glob = "usr/bin/tmux" } | OutputBin,

    mans = { glob = "usr/share/man/**" } | OutputData,
  },
  attrs =
    {
      upstream_version = version,
      license_spdx = "ISC",
      source_provenance = {
        category = 'GithubRepo,
        owner = "tmux",
        repo = "tmux",
      },
    } | Attrs,

  tests = {
    smoketest = standaloneTest "/usr/bin/tmux -V",
  },
} | BuildSpec
