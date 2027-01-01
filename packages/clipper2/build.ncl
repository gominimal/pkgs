let { subsetOf, Attrs, BuildSpec, Local, OutputData, OutputLib, Source, Test, .. } = import "minimal.ncl" in
let bash-bootstrap = import "../bash-bootstrap/build.ncl" in
let base-build = import "../base-build/build.ncl" in
let toolchain = import "../toolchain/build.ncl" in
let make = import "../make/build.ncl" in
let cmake = import "../cmake/build.ncl" in
let ninja = import "../ninja/build.ncl" in

let glibc = import "../glibc/build.ncl" in
let gcc-runtime = import "../gcc-runtime/build.ncl" in

let version = "2.0.1" in
{
  name = "clipper2",
  build_deps = [
    { file = "build.sh" } | Local,
    {
      url = "gs://minimal-staging-archives/AngusJohnson/Clipper2/Clipper2_%{version}.tar.gz",
      sha256 = "2a3693aceab4aed3e39b743e038d87701acc53cf05ed7b2013aab3e0aec5287e",
      extract = true,
      strip_prefix = "Clipper2-Clipper2_%{version}",
    } | Source,
    base-build,
    make,
    cmake,
    ninja,
    toolchain,
  ],
  runtime_deps = [
    glibc,
    subsetOf gcc-runtime ["libgcc", "libstdcpp"],
  ],

  cmd = "./build.sh",
  outputs = {
    libclipper2 = { glob = "usr/lib/libClipper2*{.so*,.a}" } | OutputLib,

    includes = { glob = "usr/include/clipper2/**" } | OutputData,
    cmake_data = { glob = "usr/lib/cmake/clipper2/*.cmake" } | OutputData,
    pkgconfigs = { glob = "usr/lib/pkgconfig/*.pc" } | OutputData,
  },

  attrs =
    {
      upstream_version = version,
      license_spdx = "BSL-1.0",
      repology_project = "clipper2",
      source_provenance = {
        category = 'GithubRepo,
        owner = "AngusJohnson",
        repo = "Clipper2",
      },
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
              g++ -std=c++17 -x c++ - -o t -lClipper2 <<'EOF'
              #include <clipper2/clipper.h>
              using namespace Clipper2Lib;
              int main() { Paths64 s{MakePath({0,0, 10,0, 10,10, 0,10})};
                Paths64 r = Union(s, FillRule::NonZero); return (r.size() == 1 && Area(r) == 100) ? 0 : 1; }
              EOF
              ./t
            "%%
          ],
        ],
      } | Test,
  },
} | BuildSpec
