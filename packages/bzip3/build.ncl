let { standaloneTest, subsetOf, Attrs, BuildSpec, Local, OutputBin, OutputData, OutputLib, Source, .. } = import "minimal.ncl" in
let gcc-runtime = import "../gcc-runtime/build.ncl" in
let base-build = import "../base-build/build.ncl" in
let make = import "../make/build.ncl" in
let pkgconf = import "../pkgconf/build.ncl" in
let toolchain = import "../toolchain/build.ncl" in
let bash = import "../bash/build.ncl" in
let coreutils = import "../coreutils/build.ncl" in
let glibc = import "../glibc/build.ncl" in

let version = "1.5.5" in
{
  name = "bzip3",
  build_deps = [
    { file = "build.sh" } | Local,
    {
      url = "https://github.com/iczelia/bzip3/releases/download/%{version}/bzip3-%{version}.tar.xz",
      sha256 = "dc4e30d4581e5b2c46ed32f4320f03ba21474afc1e89e24dda3879307a61b010",
      extract = true,
      strip_prefix = "bzip3-%{version}",
    } | Source,
    base-build,
    make,
    # 1.5.5's configure requires pkg-config (PKG_PROG_PKG_CONFIG).
    pkgconf,
    toolchain,
  ],
  runtime_deps = [
    # glibc dlopens libgcc_s.so.1 to unwind on pthread_exit and aborts without it.
    # A dlopen is not DT_NEEDED, so missing-runtime_deps can't see it.
    subsetOf gcc-runtime ["libgcc"],
    bash, # bunzip3 is a shell script
    coreutils, # numerous binaries depend on /usr/bin/env
    glibc,
  ],

  cmd = "./build.sh",
  outputs = {
    bzip3 = { glob = "usr/bin/bzip3" } | OutputBin,
    bunzip3 = { glob = "usr/bin/bunzip3" } | OutputBin,
    bz3cat = { glob = "usr/bin/bz3cat" } | OutputBin,
    bz3grep = { glob = "usr/bin/bz3grep" } | OutputBin,
    bz3less = { glob = "usr/bin/bz3less" } | OutputBin,
    bz3more = { glob = "usr/bin/bz3more" } | OutputBin,
    bz3most = { glob = "usr/bin/bz3most" } | OutputBin,

    libs = { glob = "usr/lib/libbzip3{.a,.so*}" } | OutputLib,
    ltconfigs = { glob = "usr/lib/libbzip3.la" } | OutputData,
    pkgconfigs = { glob = "usr/lib/pkgconfig/**" } | OutputData,
    headers = { glob = "usr/include/libbz3.h" } | OutputData,

    mans = { glob = "usr/share/man/**" } | OutputData,
  },

  attrs =
    {
      upstream_version = version,
      license_spdx = "LGPL-3.0-only",
      repology_project = "bzip3",
      source_provenance = {
        category = 'GithubRepo,
        owner = "iczelia",
        repo = "bzip3",
      },
    } | Attrs,

  tests = {
    smoketest = standaloneTest "/usr/bin/bzip3 --version",
  },
} | BuildSpec
