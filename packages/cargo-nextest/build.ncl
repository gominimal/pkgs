let { subsetOf, Attrs, BuildSpec, Local, OutputBin, Source, Test, .. } = import "minimal.ncl" in
let base-build = import "../base-build/build.ncl" in
let bash-bootstrap = import "../bash-bootstrap/build.ncl" in
let rust = import "../rust/build.ncl" in
let toolchain = import "../toolchain/build.ncl" in

let gcc-runtime = import "../gcc-runtime/build.ncl" in
let glibc = import "../glibc/build.ncl" in

let version = "0.9.154" in
{
  name = "cargo-nextest",
  build_deps = [
    { file = "build.sh" } | Local,
    {
      url = "https://github.com/nextest-rs/nextest/archive/refs/tags/cargo-nextest-%{version}.tar.gz",
      sha256 = "a28b89f691c23ad41b0181598be87863878dc1b2be4a8e24716abbe39c6e6205",
      extract = true,
      strip_prefix = "nextest-cargo-nextest-%{version}",
    } | Source,
    base-build,
    rust,
    toolchain,
  ],

  runtime_deps = [
    glibc,
    subsetOf gcc-runtime ["libgcc"],
  ],

  needs = {
    dns = {},
    internet = {},
  },

  cmd = "./build.sh",
  build_args = {
    include version,
  },

  outputs = {
    cargo-nextest = { glob = "usr/bin/cargo-nextest" } | OutputBin,
  },

  attrs =
    {
      upstream_version = version,
      license_spdx = "MIT OR Apache-2.0",
      source_provenance = {
        category = 'GithubRepo,
        owner = "nextest-rs",
        repo = "nextest",
      },
      build_cost_multiple = 2,
    } | Attrs,

  tests = {
    smoke =
      {
        class = 'Standalone,
        test_deps = [bash-bootstrap],
        cmds = [
          ["/bin/bash", "-c", "cargo-nextest nextest --version"],
          ["/bin/bash", "-c", "cargo-nextest nextest --help"],
        ],
      } | Test,
  },
} | BuildSpec
