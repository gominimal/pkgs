# Imported from Wolfi `lazygit` by `pkgmgr import-wolfi` (go build),
# with outputs + runtime_deps refined from a verified `minimal package` build.
let { Attrs, BuildSpec, Local, Needs, OutputBin, Source, Test, .. } = import "minimal.ncl" in
let base-build = import "../base-build/build.ncl" in
let bash-bootstrap = import "../bash-bootstrap/build.ncl" in
let grep = import "../grep/build.ncl" in
let go = import "../go/build.ncl" in
let toolchain = import "../toolchain/build.ncl" in
let glibc = import "../glibc/build.ncl" in
let version = "0.68.0" in
{
  name = "lazygit",
  build_deps = [
    { file = "build.sh" } | Local,
    {
      url = "gs://minimal-staging-archives/jesseduffield/lazygit/v%{version}.tar.gz",
      sha256 = "aca5ce2875c11c9933b50c3858299893848cbdb140100d26481303a6cda8822f",
      extract = true,
      strip_prefix = "lazygit-%{version}",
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
    lazygit = { glob = "usr/bin/lazygit" } | OutputBin,
  },
  runtime_deps = [glibc],
  attrs =
    {
      upstream_version = version,
      source_provenance = { category = 'GithubRepo, owner = "jesseduffield", repo = "lazygit" },
      license_spdx = "MIT",
    } | Attrs,
  tests = {
    smoke =
      {
        class = 'Standalone,
        test_deps = [bash-bootstrap, grep],
        cmds = [
          # Smoke test ported from the Wolfi recipe's test block.
          ["/bin/bash", "-c", "lazygit --help"],
          ["/bin/bash", "-c", "lazygit --version"],
          ["/bin/bash", "-c", "set -euo pipefail\n# Verify buildSource was embedded via ldflags\nlazygit --version 2>&1 | grep -F \"wolfiRelease\""],
        ],
      } | Test,
  },
} | BuildSpec
