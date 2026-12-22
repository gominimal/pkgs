let { standaloneTest, subsetOf, Attrs, BuildSpec, Local, OutputBin, OutputData, Source, .. } = import "minimal.ncl" in
let base-build = import "../base-build/build.ncl" in
let rust = import "../rust/build.ncl" in
let pkgconf = import "../pkgconf/build.ncl" in
let toolchain = import "../toolchain/build.ncl" in

let gcc-runtime = import "../gcc-runtime/build.ncl" in
let glibc = import "../glibc/build.ncl" in
let zlib = import "../zlib/build.ncl" in
let oniguruma = import "../oniguruma/build.ncl" in

let version = "0.27.0" in
{
  name = "bat",
  build_deps = [
    { file = "build.sh" } | Local,
    {
      url = "gs://minimal-staging-archives/sharkdp/bat/v%{version}.tar.gz",
      sha256 = "e7da57c30a7bf3c731bbc95d0be29ef14bab9e26ef8f0871df8ccaee241678dc",
      extract = true,
      strip_prefix = "bat-%{version}",
    } | Source,
    base-build,
    rust,
    pkgconf,
    toolchain,
  ],

  runtime_deps = [
    glibc,
    zlib,
    subsetOf gcc-runtime ["libgcc"],
    oniguruma,
  ],

  cmd = "./build.sh",

  outputs = {
    bat = { glob = "usr/bin/bat" } | OutputBin,
    bash_completion = { glob = "usr/share/bash-completion/completions/bat" } | OutputData,
    fish_completion = { glob = "usr/share/fish/vendor_completions.d/bat.fish" } | OutputData,
    zsh_completion = { glob = "usr/share/zsh/site-functions/_bat" } | OutputData,
  },
  attrs =
    {
      upstream_version = version,
      license_spdx = "MIT OR Apache-2.0",
      source_provenance = {
        category = 'GithubRepo,
        owner = "sharkdp",
        repo = "bat",
      },
      build_cost_multiple = 3,
    } | Attrs,

  tests = {
    smoketest = standaloneTest "/usr/bin/bat --version",
  },
} | BuildSpec
