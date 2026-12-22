let { subsetOf, Attrs, BuildSpec, Local, Needs, OutputBin, OutputData, Source, Test, .. } = import "minimal.ncl" in
let base-build = import "../base-build/build.ncl" in
let gcc-runtime = import "../gcc-runtime/build.ncl" in
let glibc = import "../glibc/build.ncl" in
let rust = import "../rust/build.ncl" in
let toolchain = import "../toolchain/build.ncl" in

let version = "0.11.0" in
{
  name = "zoxide",

  build_deps = [
    { file = "build.sh" } | Local,
    {
      url = "https://github.com/ajeetdsouza/zoxide/archive/refs/tags/v%{version}.tar.gz",
      sha256 = "86f29b85c02341f05d41407357bb061934ad0e9cb4c620cb14be39bf45a36508",
      extract = true,
      strip_prefix = "zoxide-%{version}",
    } | Source,
    base-build,
    rust,
    toolchain,
  ],

  runtime_deps = [
    glibc,
    subsetOf gcc-runtime ["libgcc"],
  ],

  needs =
    {
      dns = {},
      internet = {},
    } | Needs,

  cmd = "./build.sh",
  build_args = { include version },

  outputs = {
    zoxide = { glob = "usr/bin/zoxide" } | OutputBin,
    bash_completion = { glob = "usr/share/bash-completion/completions/zoxide" } | OutputData,
    fish_completion = { glob = "usr/share/fish/vendor_completions.d/zoxide.fish" } | OutputData,
    zsh_completion = { glob = "usr/share/zsh/site-functions/_zoxide" } | OutputData,
  },

  tests = {
    version_check =
      {
        class = 'Standalone,
        test_deps = [],
        cmds = [["zoxide", "--version"]],
      } | Test,
  },

  attrs =
    {
      upstream_version = version,
      license_spdx = "MIT",
      source_provenance = {
        category = 'GithubRepo,
        owner = "ajeetdsouza",
        repo = "zoxide",
      },
    } | Attrs,
} | BuildSpec
