# Imported from Wolfi `ruff` by `pkgmgr import-wolfi` (rust build),
# with outputs + runtime_deps refined from a verified `minimal package` build.
let { subsetOf, Attrs, BuildSpec, Local, Needs, OutputBin, Source, Test, .. } = import "minimal.ncl" in
let base-build = import "../base-build/build.ncl" in
let bash-bootstrap = import "../bash-bootstrap/build.ncl" in
let rust = import "../rust/build.ncl" in
let toolchain = import "../toolchain/build.ncl" in
let make = import "../make/build.ncl" in
let glibc = import "../glibc/build.ncl" in
let gcc-runtime = import "../gcc-runtime/build.ncl" in
let pkgconf = import "../pkgconf/build.ncl" in
let zstd = import "../zstd/build.ncl" in
let version = "0.17.8" in
{
  name = "ruff",
  build_deps = [
    { file = "build.sh" } | Local,
    {
      url = "gs://minimal-staging-archives/astral-sh/ruff/%{version}.tar.gz",
      sha256 = "53c5da87b7e8741be2d75889d4ad9481518e2877194fec9454d6f50446fe6965",
      extract = true,
      strip_prefix = "ruff-%{version}",
    } | Source,
    base-build,
    rust,
    toolchain,
    make,
    # zstd-sys links pkgs' libzstd through pkg-config instead of its
    # vendored copy (see build.sh).
    pkgconf,
    zstd,
  ],
  needs =
    {
      dns = {},
      internet = {},
    } | Needs,
  cmd = "./build.sh",
  outputs = {
    ruff = { glob = "usr/bin/ruff" } | OutputBin,
  },
  # ruff NEEDs libzstd.so.1 (build.sh checks it).
  runtime_deps = [glibc, subsetOf gcc-runtime ["libgcc"], subsetOf zstd ["libzstd"]],
  attrs =
    {
      upstream_version = version,
      source_provenance = { category = 'GithubRepo, owner = "astral-sh", repo = "ruff" },
      license_spdx = "MIT",
    } | Attrs,
  tests = {
    smoke =
      {
        class = 'Standalone,
        test_deps = [bash-bootstrap],
        cmds = [
          # Smoke test ported from the Wolfi recipe's test block.
          ["/bin/bash", "-c", "ruff --version"],
          ["/bin/bash", "-c", "ruff --help"],
          ["/bin/bash", "-c", "echo 'print(\"Hello, world!\")' > test.py\nruff check test.py || exit 1"],
          ["/bin/bash", "-c", "echo 'print(\"Hello, world!\")' > test.py\nruff check --select F401 test.py || exit 1"],
        ],
      } | Test,
  },
} | BuildSpec
