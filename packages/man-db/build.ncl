let { standaloneTest, BuildSpec, Local, OutputBin, OutputData, OutputLib, Source, .. } = import "minimal.ncl" in
let base-build = import "../base-build/build.ncl" in
let toolchain = import "../toolchain/build.ncl" in
let make = import "../make/build.ncl" in
let groff = import "../groff/build.ncl" in
let gdbm = import "../gdbm/build.ncl" in
let pkgconf = import "../pkgconf/build.ncl" in
let libpipeline = import "../libpipeline/build.ncl" in
let less = import "../less/build.ncl" in

let version = "2.13.3" in
{
  name = "man-db",
  build_deps = [
    { file = "build.sh" } | Local,
    {
      # https://download.savannah.gnu.org/releases/man-db/man-db-2.13.3.tar.xz
      url = "gs://minimal-staging-archives/man-db-%{version}.tar.xz",
      sha256 = "7c10ac705433c740af91264fc29eee471090ead63a408541ab9736284a8c9deb",
    } | Source,
    base-build,
    toolchain,
    make,
    pkgconf,
  ],
  runtime_deps = [
    gdbm,
    groff,
    libpipeline,
    less,
  ],

  cmd = "./build.sh",
  outputs = {
    sbins = { glob = "usr/sbin/*" } | OutputBin,
    bins = { glob = "usr/bin/*" } | OutputBin,

    libs = { glob = "usr/lib/man-db/libman*.so*" } | OutputLib,
    ltconfigs = { glob = "usr/lib/man-db/*.la" } | OutputData,
    libexec = { glob = "usr/libexec/man-db/*" } | OutputLib,

    etc = { glob = "usr/etc/*" } | OutputData,
    docs = { glob = "usr/share/doc/**" } | OutputData,
    mans = { glob = "usr/share/man/**" } | OutputData,
    locale = { glob = "usr/share/locale/**" } | OutputData,
  },
  attrs = {
    upstream_version = version,
    license_spdx = "(GPL-2.0-only AND GPL-3.0-only AND LGPL-2.1-only)",
  },

  tests = {
    smoketest = standaloneTest "/usr/bin/man --version",
  },
} | BuildSpec
