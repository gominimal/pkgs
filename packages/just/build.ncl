let { standaloneTest, subsetOf, Attrs, BuildSpec, Local, OutputBin, OutputData, Source, .. } = import "minimal.ncl" in
let base-build = import "../base-build/build.ncl" in
let rust = import "../rust/build.ncl" in
let toolchain = import "../toolchain/build.ncl" in

let gcc-runtime = import "../gcc-runtime/build.ncl" in
let glibc = import "../glibc/build.ncl" in

let version = "1.60.0" in
{
  name = "just",
  build_deps = [
    { file = "build.sh" } | Local,
    {
      url = "https://github.com/casey/just/archive/refs/tags/%{version}.tar.gz",
      sha256 = "cafc7ad44e53829ff49b1c678a7c203490e209b54ba2285a76a76ae28531ef59",
      extract = true,
      strip_prefix = "just-%{version}",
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
    just = { glob = "usr/bin/just" } | OutputBin,

    bash_completion = { glob = "usr/share/bash-completion/completions/just" } | OutputData,
    fish_completion = { glob = "usr/share/fish/vendor_completions.d/just.fish" } | OutputData,
    zsh_completion = { glob = "usr/share/zsh/site-functions/_just" } | OutputData,
  },
  attrs =
    {
      upstream_version = version,
      license_spdx = "CC0-1.0",
      source_provenance = {
        category = 'GithubRepo,
        owner = "casey",
        repo = "just",
      },
    } | Attrs,

  tests = {
    smoketest = standaloneTest "/usr/bin/just --version",
  },
} | BuildSpec
