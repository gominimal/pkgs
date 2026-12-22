let { Attrs, BuildSpec, Local, Needs, OutputBin, OutputData, Source, Test, .. } = import "minimal.ncl" in
let base-build = import "../base-build/build.ncl" in
let bash-bootstrap = import "../bash-bootstrap/build.ncl" in
let grep = import "../grep/build.ncl" in
let python = import "../python/build.ncl" in
let rust = import "../rust/build.ncl" in
let toolchain = import "../toolchain/build.ncl" in

let version = "1.16.0" in
{
  name = "maturin",
  build_deps = [
    { file = "build.sh" } | Local,
    {
      url = "https://github.com/PyO3/maturin/archive/refs/tags/v%{version}.tar.gz",
      sha256 = "b22d15b7dc4f27af50b831af0866bcd901bcce2433182c5b2f252dd420531c0d",
      extract = true,
      strip_prefix = "maturin-%{version}",
    } | Source,
    base-build,
    rust,
    toolchain,
  ],
  runtime_deps = [python],

  needs =
    {
      dns = {},
      internet = {},
    } | Needs,

  cmd = "./build.sh",
  build_args = {
    include version,
  },

  outputs = {
    bins = { glob = "usr/bin/maturin" } | OutputBin,
    # The PEP 517 backend (build-backend = "maturin"); it runs the maturin binary.
    backend = { glob = "usr/lib/python3.*/site-packages/maturin/**" } | OutputData,
  },

  attrs =
    {
      upstream_version = version,
      license_spdx = "MIT OR Apache-2.0",
      source_provenance = {
        category = 'GithubRepo,
        owner = "PyO3",
        repo = "maturin",
      },
    } | Attrs,

  tests = {
    version =
      {
        class = 'Standalone,
        test_deps = [bash-bootstrap, grep],
        cmds = [
          ["/bin/bash", "-c", "maturin --version | grep -q 1.16.0"],
          ["/bin/bash", "-c", "python3 -c 'import maturin; maturin.get_requires_for_build_wheel'"],
        ],
      } | Test,
  },
} | BuildSpec
