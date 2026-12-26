let { subsetOf, Attrs, BuildSpec, Local, OutputBin, OutputData, Source, Test, .. } = import "minimal.ncl" in
let base = import "../base/build.ncl" in
let bash-bootstrap = import "../bash-bootstrap/build.ncl" in
let grep = import "../grep/build.ncl" in
let coreutils = import "../coreutils/build.ncl" in
let glibc = import "../glibc/build.ncl" in
let ca-certificates = import "../ca-certificates/build.ncl" in
let bun = import "../bun/build.ncl" in
let git = import "../git/build.ncl" in
let node-lts = import "../node-lts/build.ncl" in

let version = "0.9.22" in
{
  name = "capy",
  build_deps = [
    { file = "build.sh" } | Local,
    # @capysc/cli source, hash-pinned and built from source (not the prebuilt
    # npm artifact). Referenced by url+sha256 — the source is never vendored
    # into this registry.
    {
      url = "https://github.com/capysc/capy-cli/archive/refs/tags/v%{version}.tar.gz",
      sha256 = "7f752030528a0c98d8ceb8be7a0e24a3a0a5d7e54561c602a99e8dbc460af340",
      extract = true,
      strip_prefix = "capy-cli-%{version}",
    } | Source,
    base,
    bun, # installs from upstream's bun.lock
    node-lts, # node + npm to build (tsc) and pack the CLI
  ],
  runtime_deps = [
    base,
    glibc,
    coreutils, # `capy` shebang resolves node via /usr/bin/env
    ca-certificates, # HTTPS to the Capy API (sync, decryption)
    git, # capy shells out to git for repo/branch detection
    subsetOf node-lts ["node"], # capy is a Node CLI (#!/usr/bin/env node); interpreter only, no npm (#751)
  ],

  cmd = "./build.sh",
  build_args = {
    include version,
  },

  # The dependency fetch. bun.lock, inside the pinned source tarball, fixes each
  # package's version and sha512.
  needs = { dns = {}, internet = {} },

  outputs = {
    capy = { glob = "usr/bin/capy" } | OutputBin,
    libexec = { glob = "usr/libexec/capy/**", allow_executable = true } | OutputData,
  },
  attrs =
    {
      upstream_version = version,
      license_spdx = "AGPL-3.0-only",
      source_provenance = {
        category = 'GithubRepo,
        owner = "capysc",
        repo = "capy-cli",
      },
      # Maps the developer's ~/.capy into the box so in-box capy reuses the
      # existing login instead of transporting keys. Mounted read-write so capy
      # can refresh its session and update its local cache. For trusted
      # developer shells.
      env_dir_mappings = [{ read_only = false, path = "~/.capy", class = 'Credential }],
    } | Attrs,

  tests = {
    runs =
      {
        class = 'Standalone,
        test_deps = [bash-bootstrap, node-lts, grep],
        cmds = [
          # capy must run and report its version with no auth/network/config.
          ["/bin/bash", "-c", "capy --version | grep -q '%{version}'"],
        ],
      } | Test,
  },
} | BuildSpec
