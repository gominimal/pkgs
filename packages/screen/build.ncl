let { standaloneTest, Attrs, BuildSpec, Local, OutputBin, OutputData, Source, .. } = import "minimal.ncl" in
let sed = import "../sed/build.ncl" in
let base-build = import "../base-build/build.ncl" in
let toolchain = import "../toolchain/build.ncl" in
let make = import "../make/build.ncl" in

let ncurses = import "../ncurses/build.ncl" in
let glibc = import "../glibc/build.ncl" in
let libxcrypt = import "../libxcrypt/build.ncl" in

let version = "5.0.4" in
{
  name = "screen",
  build_deps = [
    { file = "build.sh" } | Local,
    {
      url = "gs://minimal-staging-archives/screen-%{version}.tar.gz",
      sha256 = "8abd465f20e7f5e0eb506557bfdb8f9dea411667a34403aad20b6391c718aa21",
      extract = true,
      strip_prefix = "screen-%{version}",
    } | Source,
    sed,
    base-build,
    toolchain,
    make,
  ],
  runtime_deps = [
    glibc,
    ncurses,
    libxcrypt,
  ],

  cmd = "./build.sh",
  build_args = {
    include version,
  },

  outputs = {
    etcs = { glob = "etc/**" } | OutputData,
    screen = { glob = "usr/bin/screen*" } | OutputBin,

    mans = { glob = "usr/share/man/**" } | OutputData,
    screendata = { glob = "usr/share/screen/**" } | OutputData,
  },
  attrs =
    {
      upstream_version = version,
      license_spdx = "GPL-3.0-only",
      source_provenance = {
        category = 'GnuProject,
        name = "screen",
      },
    } | Attrs,

  tests = {
    smoketest = standaloneTest "/usr/bin/screen -v",
  },
} | BuildSpec
