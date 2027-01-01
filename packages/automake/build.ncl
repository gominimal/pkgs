let { standaloneTest, Attrs, BuildSpec, Local, OutputBin, OutputData, Source, .. } = import "minimal.ncl" in
let autoconf = import "../autoconf/build.ncl" in
let base-build = import "../base-build/build.ncl" in
let make = import "../make/build.ncl" in
let m4 = import "../m4/build.ncl" in
let toolchain = import "../toolchain/build.ncl" in
let zstd = import "../zstd/build.ncl" in
let perl = import "../perl/build.ncl" in

let version = "1.20" in
{
  name = "automake",
  build_deps = [
    {
      url = "gs://minimal-staging-archives/automake-%{version}.tar.xz",
      sha256 = "f6f34dad4cbe395715762b0710f7c511e39bd5cf777e6b95818ccbecf7714248"
    } | Source,
    { file = "build.sh" } | Local,
    autoconf,
    base-build,
    make,
    m4,
    toolchain,
    zstd,
  ],
  runtime_deps = [
    perl,
  ],

  cmd = "./build.sh",
  build_args = {
    include version,
  },

  outputs = {
    "automake-1.20" = { glob = "usr/bin/automake-1.20" } | OutputBin,
    aclocal = { glob = "usr/bin/aclocal" } | OutputBin,
    "aclocal-1.20" = { glob = "usr/bin/aclocal-1.20" } | OutputBin,
    automake = { glob = "usr/bin/automake" } | OutputBin,
    share_data = { glob = "usr/share/{aclocal*,automake*}/**" } | OutputData,

    docs = { glob = "usr/share/doc/**" } | OutputData,
    infos = { glob = "usr/share/info/*.info" } | OutputData,
    mans = { glob = "usr/share/man/**" } | OutputData,
  },

  attrs =
    {
      upstream_version = version,
      license_spdx = "GPL-2.0-only",
      repology_project = "automake",
      source_provenance = {
        category = 'GnuProject,
        name = "automake",
      },
    } | Attrs,

  tests = {
    smoketest = standaloneTest "/usr/bin/automake --version",
  },
} | BuildSpec
