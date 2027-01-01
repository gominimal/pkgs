let { standaloneTest, subsetOf, Attrs, BuildSpec, Local, OutputBin, OutputData, Source, Test, .. } = import "minimal.ncl" in
let base-build = import "../base-build/build.ncl" in
let bash-bootstrap = import "../bash-bootstrap/build.ncl" in
let cmake = import "../cmake/build.ncl" in
let glibc = import "../glibc/build.ncl" in
let gcc-runtime = import "../gcc-runtime/build.ncl" in
# zig 0.17 links exactly LLVM 22 (its CMake rejects any other major), and the
# default `llvm` is 23: build against the prefixed llvm-22 line
# (/usr/lib/llvm-22). gominimal/pkgs#996, inbox#1170.
let llvm-22 = import "../llvm-22/build.ncl" in
let ninja = import "../ninja/build.ncl" in
let toolchain = import "../toolchain/build.ncl" in

let version = "0.17.1" in
{
  name = "zig",
  build_deps = [
    { file = "build.sh" } | Local,
    {
      url = "https://ziglang.org/download/%{version}/zig-%{version}.tar.xz",
      sha256 = "1e89bf06610b769a8c77676c6c8d54b093a0db60f4891f2f91014829012f0e24",
    } | Source,
    base-build,
    cmake,
    llvm-22,
    ninja,
    toolchain,
  ],
  runtime_deps = [
    glibc,
    subsetOf gcc-runtime ["libgcc", "libstdcpp"],
    subsetOf llvm-22 ["libs"],
  ],

  cmd = "./build.sh",
  build_args = {
    include version,
  },

  outputs = {
    zig = { glob = "usr/bin/zig" } | OutputBin,
    lib = { glob = "usr/lib/zig/**" } | OutputData,
  },

  attrs =
    {
      upstream_version = version,
      source_provenance = {
        category = 'GithubRepo,
        owner = "ziglang",
        repo = "zig",
      },
      license_spdx = "MIT",
      env_state_wiring = [
        {
          env_var = "ZIG_LOCAL_CACHE_DIR",
          prefix = "zig-cache",
        },
        {
          env_var = "ZIG_GLOBAL_CACHE_DIR",
          prefix = "zig-global-cache",
        },
      ],
      build_cost_multiple = 3,
    } | Attrs,

  tests = {
    smoketest = standaloneTest "/bin/zig version",

    compile_run =
      {
        class = 'Standalone,
        test_deps = [bash-bootstrap, glibc],
        cmds = [
          ["/bin/bash", "-c", "echo 'const std = @import(\"std\"); pub fn main() void { std.debug.print(\"ok\\n\", .{}); }' > test.zig"],
          ["/bin/zig", "run", "test.zig"],
        ],
      } | Test,
  },
} | BuildSpec
