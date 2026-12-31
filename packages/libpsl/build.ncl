let { standaloneTest, Attrs, BuildSpec, Local, OutputBin, OutputData, OutputLib, Source, .. } = import "minimal.ncl" in
let base-build = import "../base-build/build.ncl" in
let libidn2 = import "../libidn2/build.ncl" in
let libunistring = import "../libunistring/build.ncl" in
let make = import "../make/build.ncl" in
let pkgconf = import "../pkgconf/build.ncl" in
let python-bootstrap = import "../python-bootstrap/build.ncl" in
let toolchain = import "../toolchain/build.ncl" in
let version = "0.23.3" in
{
  name = "libpsl",
  build_deps = [
    { file = "build.sh" } | Local,
    {
      url = "gs://minimal-staging-archives/libpsl-%{version}.tar.gz",
      sha256 = "93941f85a1e7bd593fa94f299233cb5dfc91cd144fd9a78a6ceb75001c5b03be"
    } | Source,
    base-build,
    make,
    pkgconf,
    python-bootstrap,
    toolchain,
  ],
  runtime_deps = [
    libidn2,
    libunistring
  ],
  cmd = "./build.sh",
  outputs = {
    # Technically this depends on /usr/bin/env, but in practice any environment that
    # will use this (i.e. a build) will have coreutils already.
    psl-make-dafsa = { glob = "usr/bin/psl-make-dafsa", allow_missing_interpreter = true } | OutputBin,
    psl = { glob = "usr/bin/psl" } | OutputBin,
    libs = { glob = "usr/lib/*.so*" } | OutputLib,

    pkgconfigs = { glob = "usr/lib/pkgconfig/**" } | OutputData,

    mans = { glob = "usr/share/man/**" } | OutputData,
    includes = { glob = "usr/include/**" } | OutputData,
  },
  attrs =
    {
      upstream_version = version,
      license_spdx = "MIT",
      source_provenance = {
        category = 'GithubRepo,
        owner = "rockdaboot",
        repo = "libpsl",
      },
    } | Attrs,

  tests = {
    smoketest = standaloneTest "/usr/bin/psl --version",
  },
} | BuildSpec
