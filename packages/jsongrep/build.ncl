let { subsetOf, BuildSpec, Local, OutputBin, Source, Test, .. } = import "minimal.ncl" in
let base-build = import "../base-build/build.ncl" in
let bash-bootstrap = import "../bash-bootstrap/build.ncl" in
let coreutils = import "../coreutils/build.ncl" in
let grep = import "../grep/build.ncl" in
let rust = import "../rust/build.ncl" in
let toolchain = import "../toolchain/build.ncl" in

let gcc-runtime = import "../gcc-runtime/build.ncl" in
let glibc = import "../glibc/build.ncl" in

let version = "0.11.0" in
{
  name = "jsongrep",
  build_deps = [
    { file = "build.sh" } | Local,
    {
      url = "https://github.com/micahkepe/jsongrep/archive/refs/tags/v%{version}.tar.gz",
      sha256 = "8721b6b34d658c236d91710e6f794bb7c8844f0447dde0c186e28c3ec744b82f",
      extract = true,
      strip_prefix = "jsongrep-%{version}",
    } | Source,
    base-build,
    rust,
    toolchain,
  ],

  runtime_deps = [
    glibc,
    subsetOf gcc-runtime ["libgcc"],
  ],

  cmd = "./build.sh",

  outputs = {
    bins = { glob = "usr/bin/jg" } | OutputBin,
  },

  attrs = {
    upstream_version = version,
    license_spdx = "MIT",
    source_provenance = {
      category = 'GithubRepo,
      owner = "micahkepe",
      repo = "jsongrep",
    },
  },

  tests = {
    version_check =
      {
        class = 'Standalone,
        test_deps = [],
        cmds = [["jg", "--version"]],
      } | Test,
    query_syntax =
      {
        class = 'Standalone,
        test_deps = [bash-bootstrap, coreutils, grep],
        cmds = [
          # setup test data
          ["/bin/bash", "-c", "echo '{\"name\":\"Alice\",\"address\":{\"city\":\"Seattle\",\"zip\":\"98101\"},\"scores\":[90,85,95]}' > data.json"],
          # field access
          ["/bin/bash", "-c", "jg 'name' --no-path data.json | grep -q '\"Alice\"'"],
          # nested field access
          ["/bin/bash", "-c", "jg 'address.city' --no-path data.json | grep -q '\"Seattle\"'"],
          # array indexing
          ["/bin/bash", "-c", "jg 'scores[0]' --no-path data.json | grep -q '^90$'"],
          # recursive descent with **
          ["/bin/bash", "-c", "echo '{\"a\":{\"name\":\"deep\"},\"name\":\"top\"}' | jg '**.name' --no-path | grep -q '\"deep\"'"],
          # wildcard
          ["/bin/bash", "-c", "echo '{\"x\":1,\"y\":2,\"z\":3}' | jg '*' --no-path --compact | wc -l | grep -q '^3$'"],
          # --count flag
          ["/bin/bash", "-c", "echo '{\"a\":{\"v\":1},\"b\":{\"v\":2}}' | jg '**.v' --count 2>&1 | grep -q 'Found matches: 2'"],
        ],
      } | Test,
  },
} | BuildSpec
