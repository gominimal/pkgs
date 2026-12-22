# Imported from Wolfi `zola` by `pkgmgr import-wolfi` (rust build),
# with outputs + runtime_deps refined from a verified `minimal package` build.
let { subsetOf, Attrs, BuildSpec, Local, Needs, OutputBin, Source, Test, .. } = import "minimal.ncl" in
let base-build = import "../base-build/build.ncl" in
let bash-bootstrap = import "../bash-bootstrap/build.ncl" in
let detbuild = import "../detbuild/build.ncl" in
let patch = import "../patch/build.ncl" in
let rust = import "../rust/build.ncl" in
let toolchain = import "../toolchain/build.ncl" in
let make = import "../make/build.ncl" in
let glibc = import "../glibc/build.ncl" in
let gcc-runtime = import "../gcc-runtime/build.ncl" in
let version = "0.23.6" in
{
  name = "zola",
  build_deps = [
    { file = "build.sh" } | Local,
    # CVE-2026-111943 (eMudhra intermediate key compromise): pins rustls-webpki
    # 0.103.16 (RUSTSEC-2026-0382, distrusts the 8 intermediates) and
    # webpki-roots / webpki-root-certs 1.0.10 (RUSTSEC-2026-0383, drops emSign ECC
    # Root CA - G3) in upstream's Cargo.lock. Lock-only: version + checksum lines
    # (plus whatever cargo had to move with them). Drop on the first upstream
    # release whose Cargo.lock already has those versions; a version bump that
    # keeps it fails at `patch` rather than silently shipping the old lock.
    { file = "cve-2026-111943-webpki-lock.patch" } | Local,
    {
      url = "gs://minimal-staging-archives/getzola/zola/v%{version}.tar.gz",
      sha256 = "193db594222cd9c1097387ce17272cbbe672c3a894c263f6f4c436a7fedb379f",
      extract = true,
      strip_prefix = "zola-%{version}",
    } | Source,
    base-build,
    detbuild,
    patch,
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
    zola = { glob = "usr/bin/zola" } | OutputBin,
  },
  runtime_deps = [glibc, subsetOf gcc-runtime ["libgcc"]],
  attrs =
    {
      upstream_version = version,
      source_provenance = { category = 'GithubRepo, owner = "getzola", repo = "zola" },
      # zola relicensed to EUPL-1.2 at v0.22 (commit 3c9131d); v0.23.3 declares
      # `license = "EUPL-1.2"` in Cargo.toml and ships only the EUPL LICENSE file.
      license_spdx = "EUPL-1.2",
    } | Attrs,
  tests = {
    smoke =
      {
        class = 'Standalone,
        test_deps = [bash-bootstrap],
        cmds = [
          # Smoke test ported from the Wolfi recipe's test block.
          ["/bin/bash", "-c", "zola --version"],
          ["/bin/bash", "-c", "zola --help"],
        ],
      } | Test,
  },
} | BuildSpec
