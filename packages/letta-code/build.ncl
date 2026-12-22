let { standaloneTest, subsetOf, Attrs, BuildSpec, Local, Needs, OutputBin, OutputData, Source, Test, .. } = import "minimal.ncl" in
let base = import "../base/build.ncl" in
let base-build = import "../base-build/build.ncl" in
let bun = import "../bun/build.ncl" in
let ca-certificates = import "../ca-certificates/build.ncl" in
let coreutils = import "../coreutils/build.ncl" in
let git = import "../git/build.ncl" in
let glib = import "../glib/build.ncl" in
let grep = import "../grep/build.ncl" in
let libvips = import "../libvips/build.ncl" in
let make = import "../make/build.ncl" in
let node-lts = import "../node-lts/build.ncl" in
let pkgconf = import "../pkgconf/build.ncl" in
let python = import "../python/build.ncl" in
let ripgrep = import "../ripgrep/build.ncl" in
let toolchain = import "../toolchain/build.ncl" in

# Letta Code is bundled with bun and runs on node. node-lts is patched to read
# the system store (/etc/ssl), so no root certificates are embedded; the
# bundle is declared because the CLI makes TLS connections. node-pty and sharp
# are compiled from source (sharp against the system libvips). The Cursor SDK
# platform packages are dropped because they ship prebuilt binaries, so the
# optional Cursor coding-agent integration is unavailable.
# sharp-package-lock.json pins the sharp build inputs. When sharp_version moves,
# update sharp-package.json, copy both files to an empty directory as
# package.json and package-lock.json, run
# `npm install --package-lock-only --ignore-scripts` there, and copy
# package-lock.json back.
let version = "0.34.110" in
let sharp_version = "0.35.5" in
{
  name = "letta-code",
  build_deps = [
    { file = "build.sh" } | Local,
    { file = "sharp-package.json" } | Local,
    { file = "sharp-package-lock.json" } | Local,
    {
      url = "https://github.com/letta-ai/letta-code/archive/refs/tags/v%{version}.tar.gz",
      sha256 = "8044d76303fbce820c6835577956191adc060391f026249da5ab5b497149e2a0",
      extract = true,
      strip_prefix = "letta-code-%{version}",
    } | Source,
    base-build,
    bun,
    make,
    node-lts,
    pkgconf,
    python,
    toolchain,
  ],

  runtime_deps = [
    base,
    ca-certificates,
    coreutils,
    git,
    glib,
    libvips,
    ripgrep,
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
    include sharp_version,
  },

  outputs = {
    letta = { glob = "usr/bin/letta" } | OutputBin,
    libexec = { glob = "usr/libexec/letta-code/**", allow_executable = true } | OutputData,
  },

  attrs =
    {
      upstream_version = version,
      license_spdx = "Apache-2.0",
      source_provenance = {
        category = 'GithubRepo,
        owner = "letta-ai",
        repo = "letta-code",
      },
    } | Attrs,

  tests = {
    smoketest = standaloneTest "/usr/bin/letta --version",
    wrapper_env =
      {
        class = 'Standalone,
        test_deps = [grep],
        cmds = [
          ["/usr/bin/grep", "-q", "LETTA_CODE_TELEM:=0", "/usr/bin/letta"],
          ["/usr/bin/grep", "-q", "DISABLE_AUTOUPDATER:=1", "/usr/bin/letta"],
        ],
      } | Test,
  },
} | BuildSpec
