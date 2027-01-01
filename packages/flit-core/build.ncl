let { Attrs, BuildSpec, Local, OutputData, Source, Test, .. } = import "minimal.ncl" in
let bash-bootstrap = import "../bash-bootstrap/build.ncl" in
let base-build = import "../base-build/build.ncl" in
let python = import "../python/build.ncl" in

let version = "4.2.0" in
{
  name = "flit-core",
  build_deps = [
    { file = "build.sh" } | Local,
    {
      url = "https://pypi.org/packages/source/f/flit-core/flit_core-%{version}.tar.gz",
      sha256 = "84e4e4d8fdd45ba2613800a3ebc6834de26d47ec9746efc3719f94181137b460",
      extract = true,
      strip_prefix = "flit_core-%{version}",
    } | Source,
    base-build,
  ],

  runtime_deps = [
    python,
  ],

  cmd = "./build.sh",

  outputs = {
    python_site_package = { glob = "usr/lib/python*/site-packages/flit_core/**" } | OutputData,
    python_dist_info = { glob = "usr/lib/python*/site-packages/flit_core-*.dist-info/**" } | OutputData,
  },

  attrs =
    {
      upstream_version = version,
      license_spdx = "BSD-3-Clause",
      source_provenance = {
        category = 'GithubRepo,
        owner = "pypa",
        repo = "flit",
      },
    } | Attrs,

  tests = {
    smoketest =
      {
        class = 'Standalone,
        test_deps = [bash-bootstrap, python],
        cmds = [
          [
            "/usr/bin/bash",
            "-c",
            m%%"
              set -e
              /usr/bin/python3 -c 'import flit_core, flit_core.buildapi; assert flit_core.__version__'
            "%%
          ],
        ],
      } | Test,
  },
} | BuildSpec
