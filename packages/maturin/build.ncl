let { Attrs, BuildSpec, Local, Needs, OutputBin, OutputData, Source, Test, .. } = import "minimal.ncl" in
let base-build = import "../base-build/build.ncl" in
let bash-bootstrap = import "../bash-bootstrap/build.ncl" in
let grep = import "../grep/build.ncl" in
let python = import "../python/build.ncl" in
let rust = import "../rust/build.ncl" in
let toolchain = import "../toolchain/build.ncl" in

let version = "1.17.3" in
{
  name = "maturin",
  build_deps = [
    { file = "build.sh" } | Local,
    {
      url = "https://github.com/PyO3/maturin/archive/refs/tags/v%{version}.tar.gz",
      sha256 = "d5ba11e9c549415fb8997c5d3cc2576d13a3d0f6c1293d1c330f080abed63d23",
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
    version_check =
      {
        class = 'Standalone,
        test_deps = [bash-bootstrap, grep],
        cmds = [
          ["/bin/bash", "-c", "maturin --version | grep -qFx 'maturin %{version}'"],
          ["/bin/bash", "-c", "python3 -c 'import maturin; maturin.get_requires_for_build_wheel'"],
        ],
      } | Test,
  },
} | BuildSpec
