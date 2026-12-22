let { standaloneTest, subsetOf, Attrs, BuildSpec, Local, OutputBin, OutputData, OutputLib, Source, .. } = import "minimal.ncl" in
let gcc-runtime = import "../gcc-runtime/build.ncl" in
let base-build = import "../base-build/build.ncl" in
let ca-certificates = import "../ca-certificates/build.ncl" in
let glibc = import "../glibc/build.ncl" in
let gmp = import "../gmp/build.ncl" in
let libidn2 = import "../libidn2/build.ncl" in
let libtasn1 = import "../libtasn1/build.ncl" in
let libunistring = import "../libunistring/build.ncl" in
let make = import "../make/build.ncl" in
let nettle = import "../nettle/build.ncl" in
let pkgconf = import "../pkgconf/build.ncl" in
let toolchain = import "../toolchain/build.ncl" in

let version = "3.8.14" in
# The gnupg.org directory is the major.minor series (v3.8/).
let api = std.string.join "." (std.array.slice 0 2 (std.string.split "." version)) in
{
  name = "gnutls",
  build_deps = [
    { file = "build.sh" } | Local,
    {
      url = "https://www.gnupg.org/ftp/gcrypt/gnutls/v%{api}/gnutls-%{version}.tar.xz",
      sha256 = "7e2d258071f5db9620aa7ff34259331d004f7beafa3eb18560cfaf60acfbf02a",
      extract = true,
      strip_prefix = "gnutls-%{version}",
    } | Source,
    base-build,
    make,
    pkgconf,
    toolchain,
  ],
  runtime_deps = [
    ca-certificates,
    glibc,
    gmp,
    libidn2,
    libtasn1,
    libunistring,
    nettle,
    # libgnutlsxx is C++: NEEDs libstdc++ and libgcc_s.
    subsetOf gcc-runtime ["libgcc", "libstdcpp"],
  ],

  cmd = "./build.sh",

  outputs = {
    gnutls-cli-debug = { glob = "usr/bin/gnutls-cli-debug" } | OutputBin,
    gnutls-serv = { glob = "usr/bin/gnutls-serv" } | OutputBin,
    gnutls-cli = { glob = "usr/bin/gnutls-cli" } | OutputBin,
    certtool = { glob = "usr/bin/certtool" } | OutputBin,
    psktool = { glob = "usr/bin/psktool" } | OutputBin,
    ocsptool = { glob = "usr/bin/ocsptool" } | OutputBin,
    libs = { glob = "usr/lib/libgnutls*.so*" } | OutputLib,
    includes = { glob = "usr/include/gnutls/**" } | OutputData,
    pkgconfigs = { glob = "usr/lib/pkgconfig/**" } | OutputData,
  },

  attrs =
    {
      upstream_version = version,
      license_spdx = "(GPL-3.0-only AND LGPL-2.1-only)",
      # Vuln-scan identity. GnuProject → pkg:generic/gnu/gnutls, which the
      # cpe_remap maps to NVD's gnu:gnutls — without this, gnutls is "dark"
      # (no provenance → never queried → reported 0/0/0 despite real CVEs).
      source_provenance = {
        category = 'GnuProject,
        name = "gnutls",
      },
    } | Attrs,

  tests = {
    smoketest = standaloneTest "/usr/bin/gnutls-cli --version",
  },
} | BuildSpec
