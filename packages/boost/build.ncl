let { subsetOf, Attrs, BuildSpec, Local, OutputData, OutputLib, Source, Test, .. } = import "minimal.ncl" in
let bash-bootstrap = import "../bash-bootstrap/build.ncl" in
let { target, .. } = import "config.ncl" in
let base-build = import "../base-build/build.ncl" in
let which = import "../which/build.ncl" in
let gcc = import "../gcc/build.ncl" in
let python = import "../python/build.ncl" in
let toolchain = import "../toolchain/build.ncl" in
let bzip2 = import "../bzip2/build.ncl" in
let xz = import "../xz/build.ncl" in
let zstd = import "../zstd/build.ncl" in
let glibc = import "../glibc/build.ncl" in

let version = "1.92.0" in
{
  name = "boost",
  build_deps = [
    { file = "build.sh" } | Local,
    {
      url = "gs://minimal-staging-archives/boost-%{version}-b2-nodocs.tar.xz",
      sha256 = "ea7b982002cc9dfbe59b0b217b206f470dc75f3de0bb2973d844118934d82411",
    } | Source,
    base-build,
    which, # the build runs `which` (gominimal/pkgs#2031)
    python,
    toolchain,
    bzip2,
    xz,
    zstd,
  ],
  runtime_deps = [
    subsetOf
      gcc
      (
        ["libgcc", "libstdcpp"]
        @ match {
          { arch = 'Amd64, .. } => ["libquadmath"],
          { arch = 'Arm64, .. } => [],
        } target
      ),
    subsetOf bzip2 ["libs"],
    subsetOf xz ["liblzma"],
    subsetOf zstd ["libzstd"],
    glibc,
  ],

  cmd = "./build.sh",

  outputs = {
    libs = { glob = "usr/lib/*" } | OutputLib,

    includes = { glob = "usr/include/boost/**" } | OutputData,
    cmake_data = { glob = "usr/lib/cmake/**/*" } | OutputData,
  },
  attrs =
    {
      upstream_version = version,
      license_spdx = "BSL-1.0",
      source_provenance = {
        category = 'GithubRepo,
        owner = "boostorg",
        repo = "boost",
      },
      build_cost_multiple = 2,
    } | Attrs,

  tests = {
    smoketest =
      {
        class = 'Standalone,
        test_deps = [bash-bootstrap, toolchain],
        cmds = [
          [
            "/usr/bin/bash",
            "-c",
            m%%"
              set -e
              g++ -x c++ - -o t -lboost_filesystem <<'EOF'
              #include <boost/version.hpp>
              #include <boost/filesystem.hpp>
              int main() { return (BOOST_VERSION > 0 && !boost::filesystem::current_path().empty()) ? 0 : 1; }
              EOF
              ./t
            "%%
          ],
        ],
      } | Test,
  },
} | BuildSpec
