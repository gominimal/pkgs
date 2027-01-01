let { standaloneTest, subsetOf, BuildSpec, Local, OutputBin, OutputLib, Source, .. } = import "minimal.ncl" in
let base-build = import "../base-build/build.ncl" in
let cmake = import "../cmake/build.ncl" in
let gcc-runtime = import "../gcc-runtime/build.ncl" in
let glibc = import "../glibc/build.ncl" in
let libusb = import "../libusb/build.ncl" in
let make = import "../make/build.ncl" in
let pkgconf = import "../pkgconf/build.ncl" in
let toolchain = import "../toolchain/build.ncl" in

let version = "1.9.0" in
{
  name = "stlink",

  build_deps = [
    { file = "build.sh" } | Local,
    {
      url = "https://github.com/stlink-org/stlink/archive/refs/tags/v%{version}.tar.gz",
      sha256 = "10d6c3bff3d5a7f6aefd00e096339822cafc65acf32e43c842369e346d2e5069",
      extract = true,
      strip_prefix = "stlink-%{version}",
    } | Source,
    base-build,
    cmake,
    libusb,
    make,
    pkgconf,
    toolchain,
  ],

  runtime_deps = [
    glibc,
    libusb,
    # Every binary and libstlink NEED libssp.so.0 (the missing-runtime_deps
    # check). Nothing shows a need for libgcc_s: no NEEDED entry is known, and
    # stlink is not in .github/scripts/libgcc_dlopen_importers.toml. It stays
    # listed until a build's NEEDED list confirms it can go.
    subsetOf gcc-runtime ["libgcc", "libssp"],
  ],

  cmd = "./build.sh",

  outputs = {
    libs = { glob = "usr/lib/libstlink.so*" } | OutputLib,
    st-flash = { glob = "usr/bin/st-flash" } | OutputBin,
    st-info = { glob = "usr/bin/st-info" } | OutputBin,
    st-trace = { glob = "usr/bin/st-trace" } | OutputBin,
    st-util = { glob = "usr/bin/st-util" } | OutputBin,
  },

  tests = {
    smoketest = standaloneTest "/bin/st-info --version",
  },

  attrs = {
    upstream_version = version,
    license_spdx = "BSD-3-Clause",
    source_provenance = {
      category = 'GithubRepo,
      owner = "stlink-org",
      repo = "stlink",
    },
  },
} | BuildSpec
