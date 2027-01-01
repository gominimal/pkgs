let { standaloneTest, subsetOf, Attrs, BuildSpec, Local, OutputBin, OutputData, OutputLib, Source, .. } = import "minimal.ncl" in
let base-build = import "../base-build/build.ncl" in
let gcc-runtime = import "../gcc-runtime/build.ncl" in
let toolchain = import "../toolchain/build.ncl" in
let make = import "../make/build.ncl" in
let glibc = import "../glibc/build.ncl" in
let python = import "../python/build.ncl" in

let version = "78.3" in
{
  name = "icu",
  build_deps = [
    { file = "build.sh" } | Local,
    # Builds ICU's data generators from its BUILD.bazel files without Bazel.
    { file = "minibazel.py" } | Local,
    # The tag, not the release tarballs: the data as text and the generators' sources, no prebuilt data.
    # Mirror of https://github.com/unicode-org/icu/archive/refs/tags/release-78.3.tar.gz (byte-identical).
    {
      url = "gs://minimal-staging-archives/icu-release-%{version}.tar.gz",
      sha256 = "f06bcab72736ee9d55689033b8198a178562354128cf38edb2afc2e67e3fd931",
    } | Source,
    base-build,
    make,
    python,
    toolchain,
  ],
  runtime_deps = [
    glibc,
    subsetOf gcc-runtime ["libgcc", "libstdcpp"],
  ],

  cmd = "./build.sh",
  build_args = {
    include version,
  },

  outputs = {
    # icu-config needs a shell
    bins = { glob = "usr/bin/*", allow_missing_interpreter = true } | OutputBin,
    sbins = { glob = "usr/sbin/*" } | OutputBin,
    libs = { glob = "usr/lib/*.{a,so*}" } | OutputLib,

    pkgconfigs = { glob = "usr/lib/pkgconfig/**" } | OutputData,
    includes = { glob = "usr/include/**" } | OutputData,
  },

  attrs =
    {
      upstream_version = version,
      license_spdx = "Unicode-3.0",
      repology_project = "icu",
      source_provenance = {
        category = 'GithubRepo,
        owner = "unicode-org",
        repo = "icu",
      },
    } | Attrs,

  tests = {
    smoketest = standaloneTest "/usr/bin/uconv --version",
  },
} | BuildSpec
