let { subsetOf, Attrs, BuildSpec, Local, Needs, OutputBin, OutputLib, Source, Test, .. } = import "minimal.ncl" in
let gcc-runtime = import "../gcc-runtime/build.ncl" in
let base-build = import "../base-build/build.ncl" in
let bash-bootstrap = import "../bash-bootstrap/build.ncl" in
let toolchain = import "../toolchain/build.ncl" in
let make = import "../make/build.ncl" in
let pkgconf = import "../pkgconf/build.ncl" in
let perl = import "../perl/build.ncl" in
let openssl = import "../openssl/build.ncl" in
let libuv = import "../libuv/build.ncl" in
let liburcu = import "../liburcu/build.ncl" in
let libcap = import "../libcap/build.ncl" in
let glibc = import "../glibc/build.ncl" in
let zlib = import "../zlib/build.ncl" in

let version = "9.20.32" in
{
  name = "dnsutils",
  build_deps = [
    { file = "build.sh" } | Local,
    {
      url = "https://downloads.isc.org/isc/bind9/%{version}/bind-%{version}.tar.xz",
      sha256 = "309b1acdd82cf7da0d43c2d4b6d995a41f8764dec9df7f214acdd741199bbf3c",
    } | Source,
    base-build,
    toolchain,
    make,
    pkgconf,
    perl,
    liburcu,
    libcap,
  ],
  runtime_deps = [
    # glibc dlopens libgcc_s.so.1 for backtrace(); without it backtrace()
    # returns no frames. A dlopen is not DT_NEEDED (missing-runtime_deps can't see it).
    subsetOf gcc-runtime ["libgcc"],
    glibc,
    openssl,
    libuv,
    liburcu,
    zlib,
  ],

  needs =
    {
      dns = {},
    } | Needs,

  cmd = "./build.sh",
  build_args = {
    include version,
  },

  outputs = {
    dig = { glob = "usr/bin/dig" } | OutputBin,
    host = { glob = "usr/bin/host" } | OutputBin,
    nslookup = { glob = "usr/bin/nslookup" } | OutputBin,
    nsupdate = { glob = "usr/bin/nsupdate" } | OutputBin,
    bins = { glob = "usr/bin/*" } | OutputBin,
    libs = { glob = "usr/lib/*.so*" } | OutputLib,
  },

  attrs =
    {
      upstream_version = version,
      license_spdx = "MPL-2.0",
    } | Attrs,

  tests = {
    dig_version =
      {
        class = 'Standalone,
        test_deps = [bash-bootstrap],
        cmds = [["/bin/bash", "-c", "dig -v"]],
      } | Test,
  },
} | BuildSpec
