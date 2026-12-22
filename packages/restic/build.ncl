# Imported from Wolfi `restic` by `pkgmgr import-wolfi` (go build),
# with outputs + runtime_deps refined from a verified `minimal package` build.
let { Attrs, BuildSpec, Local, Needs, OutputBin, Source, Test, .. } = import "minimal.ncl" in
let base-build = import "../base-build/build.ncl" in
let bash-bootstrap = import "../bash-bootstrap/build.ncl" in
let go = import "../go/build.ncl" in
let toolchain = import "../toolchain/build.ncl" in
let glibc = import "../glibc/build.ncl" in
let version = "0.20.0" in
{
  name = "restic",
  build_deps = [
    { file = "build.sh" } | Local,
    {
      url = "gs://minimal-staging-archives/restic/restic/v%{version}.tar.gz",
      sha256 = "7def5bbe05e62640f7b030b865b6f304701fd876f7836f5a6a603b56e1f4e30a",
      extract = true,
      strip_prefix = "restic-%{version}",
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
    restic = { glob = "usr/bin/restic" } | OutputBin,
  },
  runtime_deps = [glibc],
  attrs =
    {
      upstream_version = version,
      source_provenance = { category = 'GithubRepo, owner = "restic", repo = "restic" },
      license_spdx = "BSD-2-Clause",
    } | Attrs,
  tests = {
    smoke =
      {
        class = 'Standalone,
        test_deps = [bash-bootstrap],
        cmds = [
          # Smoke test ported from the Wolfi recipe's test block.
          ["/bin/bash", "-c", "restic --version 2>/dev/null || restic version"],
          ["/bin/bash", "-c", "restic --help 2>/dev/null || restic help"],
        ],
      } | Test,
  },
} | BuildSpec
