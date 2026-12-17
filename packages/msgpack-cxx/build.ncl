let { Attrs, BuildSpec, Local, OutputData, Source, Test, .. } = import "minimal.ncl" in
let base = import "../base/build.ncl" in
let cmake = import "../cmake/build.ncl" in
let ninja = import "../ninja/build.ncl" in
let toolchain = import "../toolchain/build.ncl" in

# msgpack-c's C++ library (header-only), as `find_package(msgpack-cxx CONFIG)`
# sees it. foundationdb uses it instead of downloading msgpack 3.3.0 (2020)
# at build time. 9.0.0 fixes heap overflows and use-after-frees in the
# unpacker and zone that 3.3.0 still has (msgpack-c#1183).
# Built without Boost (MSGPACK_USE_BOOST=OFF): the exported target then
# defines MSGPACK_NO_BOOST, so consumers don't need Boost for it.
let version = "9.0.0" in
{
  name = "msgpack-cxx",
  build_deps = [
    { file = "build.sh" } | Local,
    {
      url = "https://github.com/msgpack/msgpack-c/releases/download/cpp-%{version}/msgpack-cxx-%{version}.tar.gz",
      sha256 = "303d3a7321aee65eb9450db8a6c973954e00af34b88ba0c0aca236bc50bfb8a9",
      extract = true,
      strip_prefix = "msgpack-cxx-%{version}",
    } | Source,
    base,
    cmake,
    ninja,
    toolchain,
  ],
  runtime_deps = [],

  cmd = "./build.sh",

  outputs = {
    includes = { glob = "usr/include/**" } | OutputData,
    cmake_data = { glob = "usr/lib/cmake/msgpack-cxx/**" } | OutputData,
  },

  attrs =
    {
      upstream_version = version,
      license_spdx = "BSL-1.0",
      source_provenance = {
        category = 'GithubRepo,
        owner = "msgpack",
        repo = "msgpack-c",
      },
    } | Attrs,

  tests = {
    # Header-only: the headers and CMake package are where consumers look, the
    # exported target says MSGPACK_NO_BOOST, and a pack/unpack round trip works.
    round_trip =
      {
        class = 'Standalone,
        test_deps = [base, toolchain],
        cmds = [
          ["/bin/bash", "-c", "test -f /usr/include/msgpack.hpp && test -f /usr/lib/cmake/msgpack-cxx/msgpack-cxx-config.cmake && grep -q MSGPACK_NO_BOOST /usr/lib/cmake/msgpack-cxx/msgpack-cxx-targets.cmake"],
          [
            "/bin/bash",
            "-c",
            m%"
            set -euo pipefail
            cd "$(mktemp -d)"
            cat > t.cpp <<'EOF'
            #include <msgpack.hpp>
            #include <map>
            #include <string>
            int main() {
              std::map<std::string, int> in{{"a", 1}, {"b", 2}};
              msgpack::sbuffer buf;
              msgpack::pack(buf, in);
              auto oh = msgpack::unpack(buf.data(), buf.size());
              auto out = oh.get().as<std::map<std::string, int>>();
              return out == in ? 0 : 1;
            }
            EOF
            g++ -std=c++17 -DMSGPACK_NO_BOOST -o t t.cpp
            ./t
            echo "msgpack-cxx round trip passed"
          "%
          ],
        ],
      } | Test,
  },
} | BuildSpec
