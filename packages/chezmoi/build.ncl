let { Attrs, BuildSpec, Local, Needs, OutputBin, Source, Test, .. } = import "minimal.ncl" in
let base-build = import "../base-build/build.ncl" in
let bash-bootstrap = import "../bash-bootstrap/build.ncl" in
let go = import "../go/build.ncl" in
let toolchain = import "../toolchain/build.ncl" in
let glibc = import "../glibc/build.ncl" in
let version = "2.75.0" in
{
  name = "chezmoi",
  build_deps = [
    { file = "build.sh" } | Local,
    {
      url = "gs://minimal-staging-archives/twpayne/chezmoi/v%{version}.tar.gz",
      sha256 = "1b38eb49c570f76bc9dee2acacac0bffa054d8adeb7939215bae018b8e918722",
      extract = true,
      strip_prefix = "chezmoi-%{version}",
    } | Source,
    base-build,
    go,
    toolchain,
  ],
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
    chezmoi = { glob = "usr/bin/chezmoi" } | OutputBin,
  },
  runtime_deps = [glibc],
  attrs =
    {
      upstream_version = version,
      source_provenance = { category = 'GithubRepo, owner = "twpayne", repo = "chezmoi" },
      license_spdx = "MIT",
    } | Attrs,
  tests = {
    smoke =
      {
        class = 'Standalone,
        test_deps = [bash-bootstrap],
        cmds = [
          # Version/help smoke checks. The Wolfi recipe's dotfile-flow tests
          # (chezmoi init/add/apply/data/doctor) need a writable $HOME + git
          # and aren't portable to the standalone sandbox — dropped.
          ["/bin/bash", "-c", "chezmoi --version 2>/dev/null || chezmoi version"],
          ["/bin/bash", "-c", "chezmoi --help 2>/dev/null || chezmoi help"],
        ],
      } | Test,
  },
} | BuildSpec
