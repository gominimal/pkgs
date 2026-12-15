let { standaloneTest, Attrs, BuildSpec, Local, OutputBin, OutputData, OutputLib, Source, .. } = import "minimal.ncl" in
let base-build = import "../base-build/build.ncl" in
let make = import "../make/build.ncl" in
let toolchain = import "../toolchain/build.ncl" in
let libunistring = import "../libunistring/build.ncl" in
let glibc = import "../glibc/build.ncl" in
let version = "2.3.8" in
{
  name = "libidn2",
  build_deps = [
    { file = "build.sh" } | Local,
    {
      url = "gs://minimal-staging-archives/libidn2-%{version}.tar.gz",
      sha256 = "f557911bf6171621e1f72ff35f5b1825bb35b52ed45325dcdee931e5d3c0787a",
    } | Source,
    base-build,
    make,
    toolchain,
    libunistring,
  ],
  runtime_deps = [
    glibc,
    libunistring,
  ],

  cmd = "./build.sh",
  outputs = {
    idn2 = { glob = "usr/bin/idn2" } | OutputBin,
    libs = { glob = "usr/lib/*.{a,so*}" } | OutputLib,

    pkgconfigs = { glob = "usr/lib/pkgconfig/*" } | OutputData,

    mans = { glob = "usr/share/man/**" } | OutputData,
    includes = { glob = "usr/include/**" } | OutputData,
    locales = { glob = "usr/share/locale/**" } | OutputData,
  },
  attrs =
    {
      upstream_version = version,
      license_spdx = "GPL-3.0-or-later AND (GPL-2.0-or-later OR LGPL-3.0-or-later)",
      source_provenance = {
        category = 'GnuProject,
        name = "libidn2",
      },
    } | Attrs,

  tests = {
    smoketest = standaloneTest "/usr/bin/idn2 --version",
  },
} | BuildSpec
