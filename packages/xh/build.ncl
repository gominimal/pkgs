# Imported from Wolfi `xh` by `pkgmgr import-wolfi` (rust build),
# with outputs + runtime_deps refined from a verified `minimal package` build.
let { subsetOf, Attrs, BuildSpec, Local, Needs, OutputBin, Source, Test, .. } = import "minimal.ncl" in
let base-build = import "../base-build/build.ncl" in
let bash-bootstrap = import "../bash-bootstrap/build.ncl" in
let grep = import "../grep/build.ncl" in
let rust = import "../rust/build.ncl" in
let toolchain = import "../toolchain/build.ncl" in
let make = import "../make/build.ncl" in
let glibc = import "../glibc/build.ncl" in
let gcc-runtime = import "../gcc-runtime/build.ncl" in
let version = "0.26.3" in
{
  name = "xh",
  build_deps = [
    { file = "build.sh" } | Local,
    {
      url = "gs://minimal-staging-archives/ducaale/xh/v%{version}.tar.gz",
      sha256 = "8c54c7e8e878600d1a322151e0158c4fa6e6793283a45e355d0c1f87ca6d5640",
      extract = true,
      strip_prefix = "xh-%{version}",
    } | Source,
    base-build,
    rust,
    toolchain,
    make,
  ],
  needs =
    {
      dns = {},
      internet = {},
    } | Needs,
  cmd = "./build.sh",
  outputs = {
    xh = { glob = "usr/bin/xh" } | OutputBin,
    # Invoked as xhs, xh defaults to https (upstream documents the link).
    xhs = { glob = "usr/bin/xhs" } | OutputBin,
  },
  runtime_deps = [glibc, subsetOf gcc-runtime ["libgcc"]],
  attrs =
    {
      upstream_version = version,
      source_provenance = { category = 'GithubRepo, owner = "ducaale", repo = "xh" },
      license_spdx = "MIT",
    } | Attrs,
  tests = {
    smoke =
      {
        class = 'Standalone,
        test_deps = [bash-bootstrap, grep],
        cmds = [
          # Smoke test ported from the Wolfi recipe's test block.
          ["/bin/bash", "-c", "xh --version"],
          ["/bin/bash", "-c", "xh --help"],
          ["/bin/bash", "-c", "set -euo pipefail\noutput=$(xh --offline GET https://example.com)\necho \"$output\" | grep -F \"GET / HTTP\""],
          ["/bin/bash", "-c", "set -euo pipefail\noutput=$(echo '{\"key\":\"value\"}' | xh --offline POST https://example.com Content-Type:application/json)\necho \"$output\" | grep -F \"key\""],
          ["/bin/bash", "-c", "set -euo pipefail\noutput=$(xh --offline GET https://example.com X-Custom:test)\necho \"$output\" | grep -F \"X-Custom: test\""],
        ],
      } | Test,
  },
} | BuildSpec
