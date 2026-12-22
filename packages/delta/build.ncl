let { standaloneTest, subsetOf, Attrs, BuildSpec, Local, OutputBin, OutputData, Source, .. } = import "minimal.ncl" in
let base-build = import "../base-build/build.ncl" in
let rust = import "../rust/build.ncl" in
let pkgconf = import "../pkgconf/build.ncl" in
let toolchain = import "../toolchain/build.ncl" in

let gcc-runtime = import "../gcc-runtime/build.ncl" in
let glibc = import "../glibc/build.ncl" in
let diffutils = import "../diffutils/build.ncl" in
let oniguruma = import "../oniguruma/build.ncl" in
let zlib = import "../zlib/build.ncl" in

let version = "0.25.0" in
{
  name = "delta",
  build_deps = [
    { file = "build.sh" } | Local,
    {
      url = "gs://minimal-staging-archives/dandavison/delta/%{version}.tar.gz",
      sha256 = "01039e7f14e2a42c79498b188291f8a739153848fd2b8a0e1613102cb4a940fe",
      extract = true,
      strip_prefix = "delta-%{version}",
    } | Source,
    base-build,
    rust,
    pkgconf,
    toolchain,
  ],

  runtime_deps = [
    glibc,
    oniguruma,
    subsetOf diffutils ["diff", "diff3"],
    subsetOf gcc-runtime ["libgcc"],
    zlib,
  ],

  cmd = "./build.sh",

  outputs = {
    delta = { glob = "usr/bin/delta" } | OutputBin,
    bash_completion = { glob = "usr/share/bash-completion/completions/delta" } | OutputData,
    fish_completion = { glob = "usr/share/fish/vendor_completions.d/delta.fish" } | OutputData,
    zsh_completion = { glob = "usr/share/zsh/site-functions/_delta" } | OutputData,
  },
  attrs =
    {
      upstream_version = version,
      license_spdx = "MIT",
      source_provenance = {
        category = 'GithubRepo,
        owner = "dandavison",
        repo = "delta",
      },
      build_cost_multiple = 3,
    } | Attrs,

  tests = {
    smoketest = standaloneTest "/usr/bin/delta --version",
  },
} | BuildSpec
