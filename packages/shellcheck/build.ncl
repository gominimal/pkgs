let { standaloneTest, Attrs, BuildSpec, Local, OutputBin, Source, .. } = import "minimal.ncl" in
let { target, .. } = import "config.ncl" in
let base-build = import "../base-build/build.ncl" in
let glibc = import "../glibc/build.ncl" in

let version = "0.12.0" in
{
  name = "shellcheck",
  build_deps = [
    { file = "build.sh" } | Local,
    match {
      { arch = 'Amd64, .. } =>
        {
          url = "https://github.com/koalaman/shellcheck/releases/download/v%{version}/shellcheck-v%{version}.linux.x86_64.tar.xz",
          sha256 = "28827970d4166f58329182a0593f506ea54b40e34f18414ff43392baff9dc754",
        } | Source,
      { arch = 'Arm64, .. } =>
        {
          url = "https://github.com/koalaman/shellcheck/releases/download/v%{version}/shellcheck-v%{version}.linux.aarch64.tar.xz",
          sha256 = "ce1d8583a588c1065afc6808ee2d80746d463228323281e625300b3c5df35491",
        } | Source,
    } target,
    base-build,
  ],
  runtime_deps = [
    glibc,
  ],

  cmd = "./build.sh",
  build_args = {
    include version,
  },

  outputs = {
    shellcheck = { glob = "usr/bin/shellcheck" } | OutputBin,
  },

  attrs =
    {
      upstream_version = version,
      license_spdx = "GPL-3.0-or-later",
      source_provenance = {
        category = 'GithubRepo,
        owner = "koalaman",
        repo = "shellcheck",
      },
    } | Attrs,

  tests = {
    smoketest = standaloneTest "/usr/bin/shellcheck --version",
  },
} | BuildSpec
