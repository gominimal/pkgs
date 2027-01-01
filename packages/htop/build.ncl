let { standaloneTest, subsetOf, Attrs, BuildSpec, Local, OutputBin, OutputData, Source, .. } = import "minimal.ncl" in
let gcc-runtime = import "../gcc-runtime/build.ncl" in
let base-build = import "../base-build/build.ncl" in
let toolchain = import "../toolchain/build.ncl" in
let make = import "../make/build.ncl" in
let autoconf = import "../autoconf/build.ncl" in
let automake = import "../automake/build.ncl" in
let pkgconf = import "../pkgconf/build.ncl" in
let perl = import "../perl/build.ncl" in
let m4 = import "../m4/build.ncl" in

let ncurses = import "../ncurses/build.ncl" in
let glibc = import "../glibc/build.ncl" in
let libcap = import "../libcap/build.ncl" in

let version = "3.5.3" in
{
  name = "htop",
  build_deps = [
    { file = "build.sh" } | Local,
    {
      url = "gs://minimal-staging-archives/htop-dev/htop/%{version}.tar.gz",
      sha256 = "edf25ee020a5263ffbef9eef5a8c14392bf74e78b3d5c8bc64d9343dd9a82605",
      extract = true,
      strip_prefix = "htop-%{version}",
    } | Source,
    base-build,
    toolchain,
    make,
    autoconf,
    automake,
    pkgconf,
    perl,
    m4,
  ],
  runtime_deps = [
    # glibc dlopens libgcc_s.so.1 for backtrace(); without it backtrace()
    # returns no frames. A dlopen is not DT_NEEDED (missing-runtime_deps can't see it).
    subsetOf gcc-runtime ["libgcc"],
    ncurses,
    glibc,
    libcap,
  ],

  cmd = "./build.sh",

  outputs = {
    bins = { glob = "usr/bin/htop" } | OutputBin,

    desktop = { glob = "usr/share/applications/*.desktop" } | OutputData,
    icons = { glob = "usr/share/icons/**" } | OutputData,
    pixmaps = { glob = "usr/share/pixmaps/*" } | OutputData,
    mans = { glob = "usr/share/man/**" } | OutputData,
  },

  attrs =
    {
      upstream_version = version,
      license_spdx = "GPL-2.0-only",
      source_provenance = {
        category = 'GithubRepo,
        owner = "htop-dev",
        repo = "htop",
      },
    } | Attrs,

  tests = {
    smoketest = standaloneTest "/usr/bin/htop --version",
  },
} | BuildSpec
