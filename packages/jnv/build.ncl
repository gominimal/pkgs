let { subsetOf, Attrs, BuildSpec, Local, OutputBin, Source, Test, .. } = import "minimal.ncl" in
let bash-bootstrap = import "../bash-bootstrap/build.ncl" in
let base-build = import "../base-build/build.ncl" in
let rust = import "../rust/build.ncl" in
let toolchain = import "../toolchain/build.ncl" in

let gcc-runtime = import "../gcc-runtime/build.ncl" in
let glibc = import "../glibc/build.ncl" in

let version = "0.7.1" in
{
  name = "jnv",
  build_deps = [
    { file = "build.sh" } | Local,
    {
      url = "gs://minimal-staging-archives/ynqa/jnv/v%{version}.tar.gz",
      sha256 = "22423fe5d621848f2b7dd3b94511d74068b763235d07a30a191d086f6a98b6b5",
      extract = true,
      strip_prefix = "jnv-%{version}",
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
    jnv = { glob = "usr/bin/jnv" } | OutputBin,
  },

  attrs =
    {
      upstream_version = version,
      license_spdx = "MIT",
      repology_project = "jnv",
      source_provenance = {
        category = 'GithubRepo,
        owner = "ynqa",
        repo = "jnv",
      },
      build_cost_multiple = 2,
    } | Attrs,

  tests = {
    smoketest =
      {
        class = 'Standalone,
        test_deps = [bash-bootstrap],
        cmds = [
          [
            "/usr/bin/bash",
            "-c",
            m%%"
              set -e
              /usr/bin/jnv --version
            "%%
          ],
        ],
      } | Test,
  },
} | BuildSpec
