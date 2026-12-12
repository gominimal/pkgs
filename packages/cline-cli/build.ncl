let { standaloneTest, Attrs, BuildSpec, Local, Needs, OutputBin, OutputLib, Source, Test, .. } = import "minimal.ncl" in
let base = import "../base/build.ncl" in
let bash = import "../bash/build.ncl" in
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
# source: OpenTUI 0.4.3 (anomalyco/opentui) requires zig 0.15.2 and its build
# gate and uucode dependency reject the packaged zig 0.17. The npm lockfile
# pins its version and integrity hash.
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

  # base: the agent runs shell commands through /bin/bash. bash: interpreter of
  # the /usr/bin/cline wrapper. git: checkpoints and the workspace manifest.
  # ripgrep: file search and indexing.
  runtime_deps = [
    base,
    bash,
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
    install = { glob = "usr/libexec/cline/cline" } | OutputLib,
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
    wrapper_defaults =
      {
        class = 'Standalone,
        test_deps = [],
        cmds = [
          [
            "/bin/bash",
            "-c",
            "set -e; grep -q 'CLINE_TELEMETRY_DISABLED:=1' /usr/bin/cline; grep -q 'CLINE_NO_AUTO_UPDATE:=1' /usr/bin/cline; /usr/bin/cline --version",
          ],
        ],
      } | Test,
  },
} | BuildSpec
