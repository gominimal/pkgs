let { Attrs, BuildSpec, Local, OutputBin, OutputData, Source, Test, .. } = import "minimal.ncl" in
let base-build = import "../base-build/build.ncl" in
let bash-bootstrap = import "../bash-bootstrap/build.ncl" in
let grep = import "../grep/build.ncl" in
let readline = import "../readline/build.ncl" in
let make = import "../make/build.ncl" in
let toolchain = import "../toolchain/build.ncl" in

let version = "7.0.3" in
{
  name = "bc",
  build_deps = [
    {
      url = "gs://minimal-staging-archives/bc-%{version}.tar.xz",
      sha256 = "91eb74caed0ee6655b669711a4f350c25579778694df248e28363318e03c7fc4"
    } | Source,
    { file = "build.sh" } | Local,
    base-build,
    make,
    toolchain,
  ],
  runtime_deps = [
    readline,
  ],

  cmd = "./build.sh",
  build_args = {
    include version,
  },

  outputs = {
    dc = { glob = "usr/bin/dc" } | OutputBin,
    bc = { glob = "usr/bin/bc" } | OutputBin,
    mans = { glob = "usr/share/man/**" } | OutputData,
  },

  attrs =
    {
      upstream_version = version,
      license_spdx = "BSD-2-Clause",
      repology_project = "bc-gh",
      source_provenance = {
        category = 'GithubRepo,
        owner = "gavinhoward",
        repo = "bc",
      },
    } | Attrs,

  tests = {
    arithmetic =
      {
        class = 'Standalone,
        test_deps = [bash-bootstrap, grep],
        cmds = [
          ["/bin/bash", "-c", "echo '2 + 2' | bc > bc_result.txt"],
          ["/bin/bash", "-c", "grep -q '^4$' bc_result.txt"],
        ],
      } | Test,
    fp_and_scale =
      {
        class = 'Standalone,
        test_deps = [bash-bootstrap, grep],
        cmds = [
          ["/bin/bash", "-c", "echo 'scale=2; 10 / 3' | bc > bc_float.txt"],
          ["/bin/bash", "-c", "grep -q '^3.33$' bc_float.txt"],
        ],
      } | Test,
    multiline =
      {
        class = 'Standalone,
        test_deps = [bash-bootstrap, grep],
        cmds = [
          ["/bin/bash", "-c", "bc > bc_multi.txt << EOF\nx = 5\ny = 7\nx * y\nEOF"],
          ["/bin/bash", "-c", "grep -q '^35$' bc_multi.txt"],
        ],
      } | Test,
  },
} | BuildSpec
