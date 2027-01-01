let { standaloneTest, Attrs, BuildSpec, Local, OutputBin, OutputData, Source, .. } = import "minimal.ncl" in
let base-build = import "../base-build/build.ncl" in
let make = import "../make/build.ncl" in
let patch = import "../patch/build.ncl" in
let toolchain = import "../toolchain/build.ncl" in
let bash = import "../bash/build.ncl" in
let expect = import "../expect/build.ncl" in
let coreutils = import "../coreutils/build.ncl" in
let sed = import "../sed/build.ncl" in
let version = "1.6.3" in
{
  name = "dejagnu",
  build_deps = [
    { file = "build.sh" } | Local,
    {
      url = "gs://minimal-staging-archives/dejagnu-%{version}.tar.gz",
      sha256 = "87daefacd7958b4a69f88c6856dbd1634261963c414079d0c371f589cd66a2e3"
    } | Source,
    { file = "fedora-tcl9.patch" } | Local,
    base-build,
    # runs `make check` against the expect this ships with.
    expect,
    make,
    patch,
    toolchain,
  ],
  runtime_deps = [
    bash,
    expect,
    # runtest is a sh script: expr and sed (lines 39-135), and runtest.exp
    # runs `whoami` (coreutils) for the log name.
    coreutils,
    sed,
  ],

  cmd = "./build.sh",
  outputs = {
    dejagnu = { glob = "usr/bin/dejagnu" } | OutputBin,
    runtest = { glob = "usr/bin/runtest" } | OutputBin,

    includes = { glob = "usr/include/**" } | OutputData,
    usr_share_dejagnu = { glob = "usr/share/dejagnu/**/*" } | OutputData,
  },
  attrs =
    {
      upstream_version = version,
      license_spdx = "GPL-3.0-only",
      source_provenance = {
        category = 'GnuProject,
        name = "dejagnu",
      },
    } | Attrs,

  tests = {
    smoketest = standaloneTest "/usr/bin/runtest --version",
  },
} | BuildSpec
