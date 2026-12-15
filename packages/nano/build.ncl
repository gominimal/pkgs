let { standaloneTest, Attrs, BuildSpec, Local, OutputBin, OutputData, Source, .. } = import "minimal.ncl" in
let base-build = import "../base-build/build.ncl" in
let toolchain = import "../toolchain/build.ncl" in
let make = import "../make/build.ncl" in

let glibc = import "../glibc/build.ncl" in
let file = import "../file/build.ncl" in
let ncurses = import "../ncurses/build.ncl" in
let zlib = import "../zlib/build.ncl" in

let version = "9.3" in
{
  name = "nano",
  build_deps = [
    { file = "build.sh" } | Local,
    {
      url = "gs://minimal-staging-archives/nano-%{version}.tar.xz",
      sha256 = "a9affc52c9596ee0682bcdd4ceb3c0b235eb221d83d733dfd9b0dff45897cb0d",
      extract = true,
      strip_prefix = "nano-%{version}",
    } | Source,
    base-build,
    make,
    toolchain,
  ],
  runtime_deps = [
    glibc,
    file,
    ncurses,
    zlib,
  ],

  cmd = "./build.sh",
  build_args = {
    include version,
  },

  outputs = {
    bin = { glob = "usr/bin/nano" } | OutputBin,
    rnano = { glob = "usr/bin/rnano" } | OutputBin,
    languages = { glob = "usr/share/nano/*" } | OutputData,
    man = { glob = "usr/share/man/**/*" } | OutputData,
  },

  attrs =
    {
      upstream_version = version,
      license_spdx = "(GFDL-1.2-invariants-only AND GPL-3.0-only)",
      repology_project = "nano",
      source_provenance = {
        category = 'GnuProject,
        name = "nano",
      },
    } | Attrs,

  tests = {
    smoketest = standaloneTest "/usr/bin/nano --version",
  },
} | BuildSpec
