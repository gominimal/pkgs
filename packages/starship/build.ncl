let { standaloneTest, subsetOf, Attrs, BuildSpec, Local, Needs, OutputBin, OutputData, Source, .. } = import "minimal.ncl" in
let base-build = import "../base-build/build.ncl" in
let gcc-runtime = import "../gcc-runtime/build.ncl" in
let glibc = import "../glibc/build.ncl" in
let rust = import "../rust/build.ncl" in
let toolchain = import "../toolchain/build.ncl" in

let version = "1.28.1" in
{
  name = "starship",

  build_deps = [
    { file = "build.sh" } | Local,
    {
      url = "https://github.com/starship/starship/archive/refs/tags/v%{version}.tar.gz",
      sha256 = "5594f98715739cd399f5ffccedafe1ae3b159985d8bcd6cbc73ccf7e1b2c2c34",
      extract = true,
      strip_prefix = "starship-%{version}",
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
    starship = { glob = "usr/bin/starship" } | OutputBin,
    bash_completion = { glob = "usr/share/bash-completion/completions/starship" } | OutputData,
    fish_completion = { glob = "usr/share/fish/vendor_completions.d/starship.fish" } | OutputData,
    zsh_completion = { glob = "usr/share/zsh/site-functions/_starship" } | OutputData,
  },

  attrs =
    {
      upstream_version = version,
      license_spdx = "ISC",
      source_provenance = {
        category = 'GithubRepo,
        owner = "starship",
        repo = "starship",
      },
    } | Attrs,

  tests = {
    smoketest = standaloneTest "/usr/bin/starship --version",
  },
} | BuildSpec
