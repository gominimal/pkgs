# Imported from Wolfi `git-lfs` by `pkgmgr import wolfi` (go build).
# TODO: REVIEWER — verify outputs/runtime_deps + the build.sh.
let { Attrs, BuildSpec, Local, Needs, OutputBin, Source, Test, .. } = import "minimal.ncl" in
let base-build = import "../base-build/build.ncl" in
let bash-bootstrap = import "../bash-bootstrap/build.ncl" in
let grep = import "../grep/build.ncl" in
let git = import "../git/build.ncl" in
let go = import "../go/build.ncl" in
let toolchain = import "../toolchain/build.ncl" in
let glibc = import "../glibc/build.ncl" in
let version = "3.8.1" in
{
  name = "git-lfs",
  build_deps = [
    { file = "build.sh" } | Local,
    {
      url = "https://github.com/git-lfs/git-lfs/archive/refs/tags/v%{version}.tar.gz",
      sha256 = "6ab3e7ffa03014f3ca574f06c1df835ccf9e8c079a3c5c1134b95bdff9c106c0",
      extract = true,
      strip_prefix = "git-lfs-%{version}",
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
  outputs = {
    git-lfs = { glob = "usr/bin/git-lfs" } | OutputBin,
  },
  runtime_deps = [
    glibc,
    # git-lfs is a git SUBCOMMAND and shells out to git for hooks, filters and
    # every repo operation — it is unusable without it (CodeRabbit, #721).
    git,
  ],
  attrs =
    {
      upstream_version = version,
      source_provenance = { category = 'GithubRepo, owner = "git-lfs", repo = "git-lfs" },
      license_spdx = "MIT",
    } | Attrs,
  tests = {
    smoke =
      {
        class = 'Standalone,
        test_deps = [bash-bootstrap, grep],
        cmds = [
          # The Wolfi block tested `git lfs version`, which dispatches through
          # git and needs git on PATH as a test dep — it exited 127 here. What
          # this package is responsible for is the binary, so test that
          # directly; `git lfs ...` working is git's dispatch, not ours.
          ["/bin/bash", "-c", "/bin/git-lfs version | grep -q git-lfs"],
          ["/bin/bash", "-c", "/bin/git-lfs env >/dev/null"],
        ],
      } | Test,
  },
} | BuildSpec
