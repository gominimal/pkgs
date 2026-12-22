let { subsetOf, Attrs, BuildSpec, Local, OutputBin, OutputData, OutputLib, Source, Test, .. } = import "minimal.ncl" in
let autoconf = import "../autoconf/build.ncl" in
let automake = import "../automake/build.ncl" in
let base-build = import "../base-build/build.ncl" in
let bash = import "../bash/build.ncl" in
let bash-bootstrap = import "../bash-bootstrap/build.ncl" in
let coreutils = import "../coreutils/build.ncl" in
let grep = import "../grep/build.ncl" in
let cmake = import "../cmake/build.ncl" in
let gcc-runtime = import "../gcc-runtime/build.ncl" in
let glibc = import "../glibc/build.ncl" in
let libtool = import "../libtool/build.ncl" in
let m4 = import "../m4/build.ncl" in
let make = import "../make/build.ncl" in
let perl = import "../perl/build.ncl" in
let pkgconf = import "../pkgconf/build.ncl" in
let python = import "../python/build.ncl" in
let toolchain = import "../toolchain/build.ncl" in
let zlib = import "../zlib/build.ncl" in

let version = "6.12.0.206" in
{
  name = "mono",
  build_deps = [
    { file = "build.sh" } | Local,
    {
      # Sourced from the GitHub tag `mono-%{version}` (commit 0cbf0e2),
      # mirrored to our archive bucket. The mono/mono GitHub repo has no
      # release asset, and download.mono-project.com is Microsoft-archived
      # infra (last touched 2024) that may disappear; this is a prepared
      # `git archive --recurse-submodules` of the tag (source + the
      # external/ submodules bundled, autotools generated at build time).
      url = "gs://minimal-staging-archives/mono/mono/mono-%{version}.tar.gz",
      sha256 = "c4074f319f801711f23aad8e52c8d8752405b2966d2566bccd2ab23e326ff146",
    } | Source,
    autoconf,
    automake,
    base-build,
    cmake,
    libtool,
    m4,
    make,
    perl,
    pkgconf,
    python,
    toolchain,
  ],
  runtime_deps = [
    bash, # mcs and the other usr/bin wrappers are #!/bin/sh scripts
    glibc,
    zlib,
    subsetOf gcc-runtime ["libgcc", "libstdcpp"],
  ],

  cmd = "./build.sh",
  build_args = {
    include version,
  },

  outputs = {
    bins = { glob = "usr/bin/{mono,mono-sgen,mono-boehm,pedump,monow,sgen-grep-binprot,mono-hang-watchdog}" } | OutputBin,
    scripts = { glob = "usr/bin/*", allow_executable = true } | OutputData,
    libs = { glob = "usr/lib/*.so*" } | OutputLib,
    mono-libs = { glob = "usr/lib/mono/**", allow_executable = true } | OutputData,
    etc = { glob = "usr/etc/mono/**" } | OutputData,
    includes = { glob = "usr/include/mono-2.0/**" } | OutputData,
    pkgconfigs = { glob = "usr/lib/pkgconfig/*.pc" } | OutputData,
  },

  attrs =
    {
      upstream_version = version,
      license_spdx = "(MIT AND BSD-3-Clause)",
      build_cost_multiple = 2,
      source_provenance = {
        category = 'GithubRepo,
        owner = "mono",
        repo = "mono",
      },
    } | Attrs,

  tests = {
    version_check =
      {
        class = 'Standalone,
        test_deps = [],
        cmds = [
          ["/bin/mono", "--version"],
          ["/bin/mcs", "--version"],
        ],
      } | Test,

    compile_hello_world =
      {
        class = 'Standalone,
        test_deps = [bash-bootstrap, coreutils, grep],
        cmds = [
          ["/bin/bash", "-c", "cat > hello.cs << 'EOF'\nusing System;\nclass Hello {\n    static void Main() {\n        Console.WriteLine(\"Hello Mono\");\n    }\n}\nEOF"],
          ["/bin/mcs", "hello.cs"],
          ["/bin/bash", "-c", "mono hello.exe | grep -q '^Hello Mono$'"],
        ],
      } | Test,

    compile_math =
      {
        class = 'Standalone,
        test_deps = [bash-bootstrap, coreutils, grep],
        cmds = [
          ["/bin/bash", "-c", "cat > math.cs << 'EOF'\nusing System;\nclass MathTest {\n    static void Main() {\n        Console.WriteLine(2 + 2);\n        Console.WriteLine(10 * 5);\n    }\n}\nEOF"],
          ["/bin/mcs", "math.cs"],
          ["/bin/bash", "-c", "mono math.exe | head -1 | grep -q '^4$'"],
          ["/bin/bash", "-c", "mono math.exe | tail -1 | grep -q '^50$'"],
        ],
      } | Test,

    compile_with_library =
      {
        class = 'Standalone,
        test_deps = [bash-bootstrap, coreutils, grep],
        cmds = [
          ["/bin/bash", "-c", "cat > mylib.cs << 'EOF'\nnamespace MyLib {\n    public class Greeter {\n        public static string Greet(string name) {\n            return \"Hello, \" + name;\n        }\n    }\n}\nEOF"],
          ["/bin/mcs", "-target:library", "mylib.cs"],
          ["/bin/bash", "-c", "cat > main.cs << 'EOF'\nusing System;\nusing MyLib;\nclass Program {\n    static void Main() {\n        Console.WriteLine(Greeter.Greet(\"World\"));\n    }\n}\nEOF"],
          ["/bin/mcs", "-r:mylib.dll", "main.cs"],
          ["/bin/bash", "-c", "mono main.exe | grep -q '^Hello, World$'"],
        ],
      } | Test,
  },
} | BuildSpec
