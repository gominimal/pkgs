let { standaloneTest, subsetOf, Attrs, BuildSpec, Local, Needs, OutputBin, OutputData, Source, Test, .. } = import "minimal.ncl" in
let base-build = import "../base-build/build.ncl" in
let bash = import "../bash/build.ncl" in
let bash-bootstrap = import "../bash-bootstrap/build.ncl" in
let ca-certificates = import "../ca-certificates/build.ncl" in
let coreutils = import "../coreutils/build.ncl" in
let fd = import "../fd/build.ncl" in
let libxcb = import "../libxcb/build.ncl" in
let node-lts = import "../node-lts/build.ncl" in
let pnpm = import "../pnpm/build.ncl" in
let ripgrep = import "../ripgrep/build.ncl" in
let toolchain = import "../toolchain/build.ncl" in

let version = "2.10.0" in
{
  name = "kimi-code",
  build_deps = [
    { file = "build.sh" } | Local,
    {
      url = "https://github.com/MoonshotAI/kimi-code/archive/refs/tags/@moonshot-ai/kimi-code@%{version}.tar.gz",
      sha256 = "b39d5eeaac7ba2df36424f8adfda87826000543d1952811e85cee219517c18b3",
      extract = true,
      strip_prefix = "kimi-code--moonshot-ai-kimi-code-%{version}",
    } | Source,
    base-build,
    libxcb,
    node-lts,
    pnpm,
    toolchain,
  ],

  # The CLI runs on node-lts, which reads /etc/ssl/certs by default, so the
  # system store is declared next to the interpreter. The X11 clipboard helper
  # links libxcb.so.1. The shell tool of the agent runs commands through bash.
  runtime_deps = [
    bash,
    ca-certificates,
    coreutils,
    fd,
    ripgrep,
    subsetOf libxcb ["libs"],
    subsetOf node-lts ["node"],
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
    kimi = { glob = "usr/bin/kimi" } | OutputBin,
    libexec = { glob = "usr/libexec/kimi-code/**", allow_executable = true } | OutputData,
  },

  attrs =
    {
      upstream_version = version,
      license_spdx = "MIT",
      build_cost_multiple = 3,
      source_provenance = {
        category = 'GithubRepo,
        owner = "MoonshotAI",
        repo = "kimi-code",
      },
    } | Attrs,

  tests = {
    smoketest = standaloneTest "/bin/kimi --version",
    wrapper_defaults =
      {
        class = 'Standalone,
        test_deps = [bash-bootstrap],
        cmds = [
          ["/bin/bash", "-c", "set -e; w=$(< /usr/bin/kimi); [[ $w == *KIMI_DISABLE_TELEMETRY:=1* ]]; [[ $w == *KIMI_CODE_NO_AUTO_UPDATE:=1* ]]; /usr/bin/kimi --version"],
        ],
      } | Test,
  },
} | BuildSpec
