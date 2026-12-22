let { subsetOf, Attrs, BuildSpec, Local, OutputBin, OutputData, Source, Test, .. } = import "minimal.ncl" in
let bash-bootstrap = import "../bash-bootstrap/build.ncl" in
let base-build = import "../base-build/build.ncl" in
let rust = import "../rust/build.ncl" in
let toolchain = import "../toolchain/build.ncl" in

let gcc-runtime = import "../gcc-runtime/build.ncl" in
let glibc = import "../glibc/build.ncl" in

let version = "0.15.0" in
{
  name = "bottom",
  build_deps = [
    { file = "build.sh" } | Local,
    {
      url = "gs://minimal-staging-archives/ClementTsang/bottom/%{version}.tar.gz",
      sha256 = "9b38fd551ef9e67bb8dc09a658e7c9594913fc5c43154f264d5b776416ad1c4d",
      extract = true,
      strip_prefix = "bottom-%{version}",
    } | Source,
    base-build,
    rust,
    toolchain,
  ],

  runtime_deps = [
    glibc,
    subsetOf gcc-runtime ["libgcc", "libstdcpp"],
  ],

  cmd = "./build.sh",

  outputs = {
    btm = { glob = "usr/bin/btm" } | OutputBin,
    bash_completion = { glob = "usr/share/bash-completion/completions/btm" } | OutputData,
    fish_completion = { glob = "usr/share/fish/vendor_completions.d/btm.fish" } | OutputData,
    zsh_completion = { glob = "usr/share/zsh/site-functions/_btm" } | OutputData,
  },

  attrs =
    {
      upstream_version = version,
      license_spdx = "MIT",
      repology_project = "bottom",
      source_provenance = {
        category = 'GithubRepo,
        owner = "ClementTsang",
        repo = "bottom",
      },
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
              /usr/bin/btm --version
            "%%
          ],
        ],
      } | Test,
  },
} | BuildSpec
