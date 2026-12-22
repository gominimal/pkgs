let { subsetOf, BuildSpec, Local, OutputBin, OutputData, OutputLib, Source, Test, .. } = import "minimal.ncl" in

let version = "1.86.1" in

let base-build = import "../base-build/build.ncl" in
let bash-bootstrap = import "../bash-bootstrap/build.ncl" in
let binutils = import "../binutils/build.ncl" in
let cmake = import "../cmake/build.ncl" in
let gcc-runtime = import "../gcc-runtime/build.ncl" in
let glibc = import "../glibc/build.ncl" in
let linux_headers = import "../linux_headers/build.ncl" in
let make = import "../make/build.ncl" in
let toolchain = import "../toolchain/build.ncl" in

let abseil-cpp = import "../abseil-cpp/build.ncl" in
let c-ares = import "../c-ares/build.ncl" in
let openssl = import "../openssl/build.ncl" in
let protobuf = import "../protobuf/build.ncl" in
let re2 = import "../re2/build.ncl" in
let zlib = import "../zlib/build.ncl" in
let ca-certificates = import "../ca-certificates/build.ncl" in
let python = import "../python/build.ncl" in

{
  name = "grpc",

  build_deps = [
    { file = "build.sh" } | Local,
    {
      url = "https://github.com/grpc/grpc/archive/refs/tags/v%{version}.tar.gz",
      sha256 = "b53ea98ecd8f5faeb0243aa51e9890ebe2e3350c7c1fbb32b5704cea08d95f29",
      extract = true,
      strip_prefix = "grpc-%{version}",
    } | Source,
    # grpc 1.84.0 added `third_party/grpc-proto` as a git submodule, which the
    # GitHub tag archive leaves empty (CMake then can't find
    # grpc/reflection/v1/reflection.proto). Pinned to the submodule commit at
    # v1.86.1; the sha256 is the one grpc's own CMakeLists.txt records for this
    # archive. build.sh unpacks it into place. Re-check the pin on every bump.
    {
      url = "https://github.com/grpc/grpc-proto/archive/dd549fc4ed04b60b0fdd3866b82ef0a7c87c6e4f.tar.gz",
      sha256 = "6aaa807572edfe307eaddc15161ce684d02d054e3fca36b38993efc85575ddfa",
      extract = false,
    } | Source,
    base-build,
    toolchain,
    make,
    cmake,
    abseil-cpp,
    c-ares,
    openssl,
    protobuf,
    re2,
    zlib,
  ],

  runtime_deps = [
    glibc,
    # The system trust store grpc reads instead of its own roots.pem (build.sh).
    ca-certificates,
    subsetOf gcc-runtime ["libgcc", "libstdcpp"],
    abseil-cpp,
    c-ares,
    openssl,
    protobuf,
    re2,
    zlib,
  ],

  cmd = "./build.sh",
  build_args = {
    include version,
  },

  outputs = {
    bins = { glob = "usr/bin/*" } | OutputBin,
    libs = { glob = "usr/lib/*.so*" } | OutputLib,
    headers = { glob = "usr/include/**" } | OutputData,
    cmake = { glob = "usr/lib/cmake/**" } | OutputData,
    pkgconfig = { glob = "usr/lib/pkgconfig/**" } | OutputData,
  },

  attrs = {
    upstream_version = version,
    source_provenance = {
      category = 'GithubRepo,
      owner = "grpc",
      repo = "grpc",
    },
  },

  tests = {
    # No private trust store: the system bundle (ca-certificates, with the
    # CVE-2026-111943 distrust applied) is what grpc's C core loads.
    system_trust_store =
      {
        class = 'Standalone,
        test_deps = [bash-bootstrap],
        cmds = [
          ["/bin/bash", "-c", "test ! -e /usr/share/grpc/roots.pem && test -s /etc/ssl/certs/ca-certificates.crt"],
        ],
      } | Test,
    link_and_run =
      {
        class = 'Standalone,
        test_deps = [bash-bootstrap, toolchain, binutils, linux_headers],
        cmds = [
          ["/bin/bash", "-c", "echo '#include <grpc/grpc.h>\nint main() { grpc_init(); grpc_shutdown(); return 0; }' > test.c"],
          ["/bin/gcc", "test.c", "-lgrpc", "-o", "test"],
          ["./test"],
        ],
      } | Test,
    plugin_check =
      {
        class = 'Standalone,
        test_deps = [bash-bootstrap],
        cmds = [
          ["/bin/bash", "-c", "for p in cpp csharp node objective_c php python ruby; do command -v grpc_${p}_plugin > /dev/null || exit 1; done"],
        ],
      } | Test,
    proto_compile =
      {
        class = 'Standalone,
        test_deps = [bash-bootstrap, toolchain, binutils, protobuf, python, linux_headers],
        cmds = [
          ["/bin/bash", "-c", "echo 'syntax = \"proto3\"; package test; service Echo { rpc Ping (Message) returns (Message) {} } message Message { string body = 1; }' > test.proto"],
          ["/bin/bash", "-c", "protoc --cpp_out=. test.proto"],
          ["/bin/bash", "-c", "for p in cpp csharp node objective_c php python ruby; do protoc --plugin=protoc-gen-grpc_${p}=$(command -v grpc_${p}_plugin) --grpc_${p}_out=. test.proto; done"],
          ["/bin/bash", "-c", "g++ -c test.pb.cc test.grpc.pb.cc -std=c++17"],
        ],
      } | Test,
  },
} | BuildSpec
