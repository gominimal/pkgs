let { standaloneTest, Attrs, BuildSpec, Local, OutputBin, OutputData, Source, .. } = import "minimal.ncl" in
let base-build = import "../base-build/build.ncl" in
let which = import "../which/build.ncl" in
let toolchain = import "../toolchain/build.ncl" in
let coreutils = import "../coreutils/build.ncl" in
let autoconf = import "../autoconf/build.ncl" in
let automake = import "../automake/build.ncl" in
let bash = import "../bash/build.ncl" in
let m4 = import "../m4/build.ncl" in
let pkgconf = import "../pkgconf/build.ncl" in
let libtool = import "../libtool/build.ncl" in
let perl = import "../perl/build.ncl" in
let make = import "../make/build.ncl" in
let bash = import "../bash/build.ncl" in
let gawk = import "../gawk/build.ncl" in
let version = "0.15.2" in
{
  name = "check",
  build_deps = [
    { file = "build.sh" } | Local,
    {
      # https://github.com/libcheck/check/releases/download/0.15.2/check-0.15.2.tar.gz
      url = "gs://minimal-staging-archives/check-%{version}.tar.gz",
      sha256 = "a8de4e0bacfb4d76dd1c618ded263523b53b85d92a146d8835eb1a52932fa20a",
    } | Source,
    base-build,
    which, # the build runs `which` (gominimal/pkgs#2031)
    toolchain,
    coreutils,
    automake,
    autoconf,
    m4,
    pkgconf,
    libtool,
    perl,
    bash,
    make,
  ],
  runtime_deps = [
    bash,
    gawk,
  ],

  cmd = "./build.sh",
  outputs = {
    checkmk = { glob = "usr/bin/checkmk" } | OutputBin,
    mans = { glob = "usr/share/man/**" } | OutputData,
  },
  attrs =
    {
      upstream_version = version,
      license_spdx = "LGPL-2.1-or-later",
      source_provenance = {
        category = 'GithubRepo,
        owner = "libcheck",
        repo = "check",
      },
    } | Attrs,

  tests = {
    smoketest = standaloneTest "/usr/bin/checkmk --version",
  },
} | BuildSpec
