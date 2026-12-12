let { standaloneTest, Attrs, BuildSpec, Local, Needs, OutputBin, Source, .. } = import "minimal.ncl" in
let base = import "../base/build.ncl" in
let bun = import "../bun/build.ncl" in
let ca-certificates = import "../ca-certificates/build.ncl" in
let git = import "../git/build.ncl" in
let glibc = import "../glibc/build.ncl" in
let ripgrep = import "../ripgrep/build.ncl" in

# The CLI is released from the cline/cline monorepo under `cli-v*` tags. It is
# compiled with `bun build --compile`, so the binary embeds the packaged bun
# runtime, which trusts the system CA store by default.
#
# The binary also embeds a prebuilt libopentui.so (Zig, from the npm package
# @opentui/core-linux-<arch>) for the terminal UI. It is not rebuilt from
# source: no opentui package exists here and the library is not a standalone
# release. The npm lockfile pins its version and integrity hash.
let version = "3.0.76" in
{
  name = "cline-cli",
  build_deps = [
    { file = "build.sh" } | Local,
    {
      url = "https://github.com/cline/cline/archive/refs/tags/cli-v%{version}.tar.gz",
      sha256 = "a281366a59eb4d02b90c3188b8a9220d62ce89c996ed795862477b1838baf8f8",
      extract = true,
      strip_prefix = "cline-cli-v%{version}",
    } | Source,
    base,
    bun,
  ],

  # base: the agent runs shell commands through /bin/bash. git: checkpoints and
  # the workspace manifest. ripgrep: file search and indexing.
  runtime_deps = [
    base,
    ca-certificates,
    git,
    glibc,
    ripgrep,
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
    cline = { glob = "usr/bin/cline" } | OutputBin,
  },

  attrs =
    {
      upstream_version = version,
      license_spdx = "Apache-2.0",
      source_provenance = {
        category = 'GithubRepo,
        owner = "cline",
        repo = "cline",
      },
    } | Attrs,

  tests = {
    smoketest = standaloneTest "/usr/bin/cline --version",
  },
} | BuildSpec
