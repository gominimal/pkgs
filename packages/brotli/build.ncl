# Imported from Wolfi `brotli` by `pkgmgr import-wolfi` (cmake build),
# with outputs + runtime_deps refined from a verified `minimal package` build.
let { Attrs, BuildSpec, Local, OutputBin, OutputData, OutputLib, Source, Test, .. } = import "minimal.ncl" in
let base-build = import "../base-build/build.ncl" in
let bash-bootstrap = import "../bash-bootstrap/build.ncl" in
let coreutils = import "../coreutils/build.ncl" in
let diffutils = import "../diffutils/build.ncl" in
let cmake = import "../cmake/build.ncl" in
let ninja = import "../ninja/build.ncl" in
let pkgconf = import "../pkgconf/build.ncl" in
let toolchain = import "../toolchain/build.ncl" in
let glibc = import "../glibc/build.ncl" in
let version = "1.2.1" in
{
  name = "brotli",
  build_deps = [
    { file = "build.sh" } | Local,
    base-build,
    cmake,
    ninja,
    pkgconf,
    toolchain,
    glibc,
    {
      url = "gs://minimal-staging-archives/google/brotli/v%{version}.tar.gz",
      sha256 = "98d35d11a78dc453aebb7d10c3748f3f73ff78c8267c0dc697b8631f67bf7e8f",
      extract = true,
      strip_prefix = "brotli-%{version}",
    } | Source,
  ],
  cmd = "./build.sh",
  outputs = {
    brotli = { glob = "usr/bin/brotli" } | OutputBin,
    libs = { glob = "usr/lib/*.so*" } | OutputLib,
    includes = { glob = "usr/include/**" } | OutputData,
    pkgconfig = { glob = "usr/lib/pkgconfig/*.pc" } | OutputData,
    mans = { glob = "usr/share/man/**" } | OutputData,
  },
  runtime_deps = [glibc],
  attrs =
    {
      upstream_version = version,
      source_provenance = { category = 'GithubRepo, owner = "google", repo = "brotli" },
      license_spdx = "MIT",
    } | Attrs,
  tests = {
    smoke =
      {
        class = 'Standalone,
        test_deps = [bash-bootstrap, coreutils, diffutils],
        cmds = [
          # Smoke test ported from the Wolfi recipe's test block.
          ["/bin/bash", "-c", "brotli --help"],
          ["/bin/bash", "-c", "brotli --version"],
          ["/bin/bash", "-c", "echo \"Hello, Brotli compression test\" > original.txt\ncp original.txt copy.txt\nbrotli original.txt\ntest -f original.txt.br\nrm original.txt  # Remove original before decompressing\nbrotli --decompress original.txt.br\ndiff original.txt copy.txt"],
          ["/bin/bash", "-c", "echo \"Testing different compression levels\" > level_test.txt\nbrotli -q 1 level_test.txt -o level1.br\nbrotli -q 11 level_test.txt -o level11.br\ntest -f level1.br\ntest -f level11.br\nbrotli --decompress level1.br\nbrotli --decompress level11.br\ndiff level_test.txt level1\ndiff level_test.txt level11"],
          ["/bin/bash", "-c", "echo \"Testing stream compression\" > stream\ncat stream | brotli > stream.br\nbrotli --decompress < stream.br > stream_decoded\ndiff stream stream_decoded"],
        ],
      } | Test,
  },
} | BuildSpec
