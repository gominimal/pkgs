# AeneasVerif/charon — the Rust binary that reads Rust source and emits the
# `.llbc` that aeneas consumes. A `rustc_private` tool (charon-driver links the
# compiler's internal librustc_driver.so), so it builds against the pinned
# `rust-nightly-charon` toolchain, offline from a vendored crate set.
#
# Pinned to commit bea3fcc27f625ee05ffe2a1acd1d761e8d2f32b9 (v0.1.343, 2026-12-15) — the same
# commit charon-ml is pinned to. Source is the shared AeneasVerif/charon repo
# tarball; the 331-crate dependency set is vendored (charon-vendor-*.tar.gz) so
# the build is hermetic + offline (no `needs { internet }`).
let { subsetOf, Attrs, BuildSpec, Local, OutputBin, Source, Test, .. } = import "minimal.ncl" in
let base-build = import "../base-build/build.ncl" in
let bash-bootstrap = import "../bash-bootstrap/build.ncl" in
let glibc = import "../glibc/build.ncl" in
let zlib = import "../zlib/build.ncl" in
let gcc = import "../gcc/build.ncl" in
let make = import "../make/build.ncl" in
let gcc-runtime = import "../gcc-runtime/build.ncl" in
let toolchain = import "../toolchain/build.ncl" in
let grep = import "../grep/build.ncl" in
let rust-nightly-charon = import "../rust-nightly-charon/build.ncl" in
let version = "0.1.343" in
{
  name = "charon",
  build_deps = [
    { file = "build.sh" } | Local,
    {
      # The AeneasVerif/charon repo (shared with charon-ml); the Rust workspace
      # lives in its charon/ subdir.
      url = "gs://minimal-staging-archives/charon-ml-%{version}.tar.gz",
      sha256 = "82ff7d054dcc8e8b1bc6fc2aa25c8b23d655b962557db52338298310854fa821",
      extract = true,
      strip_prefix = "AeneasVerif-charon-bea3fcc", # github sha-suffixed top-dir
    } | Source,
    {
      # `cargo vendor` of the charon/ workspace (331 crates, from crates.io and three git repos),
      # extracted by build.sh into charon/vendor/ for an offline build.
      url = "gs://minimal-staging-archives/charon-vendor-%{version}.tar.gz",
      sha256 = "f9b0ed01ed458dd9281c9cccedf207cd6192d12459fe220b0be40bd9666d1361",
      extract = false,
    } | Source,
    {
      # crates/minirust: a git submodule (Nadrieril/minirust, a fork of
      # minirust/minirust, branch bump-toolchain; Apache-2.0 OR MIT) that GitHub's
      # archive omits. Since charon 75b7a1c ("Use miniutil", after 0.1.281) the default
      # `minirust` feature builds crates/miniutil, whose lib is the submodule's tooling/miniutil/src.
      # Pinned to the gitlink at this charon commit (c0b555e5b15accc6c1366b1d911a1bfd49c3d9d0);
      # re-check `git ls-tree <charon commit> crates/minirust` on every bump.
      # Extracted by build.sh into crates/minirust.
      url = "gs://minimal-staging-archives/charon-minirust-c0b555e.tar.gz",
      sha256 = "4380fe1dbde99cd50b6a452e07021f4474e8a7d290ffff7776f274cb78f952a4",
      extract = false,
    } | Source,
    base-build,
    rust-nightly-charon,
    gcc,
    make, # tikv-jemalloc-sys builds jemalloc with it
    toolchain,
  ],
  runtime_deps = [
    # charon shells out to `rustc --print sysroot`; charon-driver dynamically
    # links librustc_driver.so — both need the nightly sysroot present.
    rust-nightly-charon,
    glibc,
    zlib,
    subsetOf gcc-runtime ["libgcc", "libstdcpp"],
  ],
  cmd = "./build.sh",
  outputs = {
    charon = { glob = "usr/bin/charon" } | OutputBin,
    charon-driver = { glob = "usr/bin/charon-driver" } | OutputBin,
  },
  attrs =
    {
      upstream_version = version,
      license_spdx = "Apache-2.0",
      source_provenance = {
        category = 'GithubRepo,
        owner = "AeneasVerif",
        repo = "charon",
      },
      build_cost_multiple = 3,
    } | Attrs,
  tests = {
    runs =
      {
        class = 'Standalone,
        test_deps = [bash-bootstrap, rust-nightly-charon, glibc, zlib, gcc, grep],
        cmds = [
          # --help is before toolchain resolution, so it doesn't need rustup /
          # CHARON_TOOLCHAIN_IS_IN_PATH — just proves the binary links + runs.
          ["/bin/sh", "-c", "/usr/bin/charon --help 2>&1 | grep -qiE 'charon|rustc|cargo|llbc'"],
        ],
      } | Test,
  },
} | BuildSpec
