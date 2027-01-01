let { standaloneTest, subsetOf, Attrs, BuildSpec, Local, Needs, OutputBin, OutputData, Test, .. } = import "minimal.ncl" in
let base = import "../base/build.ncl" in
let bash = import "../bash/build.ncl" in
let bash-bootstrap = import "../bash-bootstrap/build.ncl" in
let coreutils = import "../coreutils/build.ncl" in
let node-lts = import "../node-lts/build.ncl" in

# pi is the Pi coding agent (pi.dev), published to npm as
# @earendil-works/pi-coding-agent. It is installed from npm with a committed
# lockfile, which pins pi and every dependency by sha512, rather than built from
# the GitHub monorepo, whose build needs the tsgo native TS compiler and a
# multi-package workspace, neither of which is warranted for an npm artifact.
# The upstream tarball carries no lockfile. The `#!/usr/bin/env node`
# shebang of the installed bin is served by coreutils(env) + node. usr/bin/pi is
# a bash wrapper that adds the Minimal extension and skill when
# /usr/share/pi/minimal exists.
let version = "1.11.0" in
{
  name = "pi-coding-agent",
  build_deps = [
    { file = "build.sh" } | Local,
    { file = "package.json" } | Local,
    { file = "package-lock.json" } | Local,
    base,
    node-lts,
  ],
  runtime_deps = [
    bash,
    coreutils,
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
    pi = { glob = "usr/bin/pi" } | OutputBin,
    libexec = { glob = "usr/libexec/pi/**", allow_executable = true } | OutputData,
  },

  attrs =
    {
      upstream_version = version,
      license_spdx = "MIT",
      source_provenance = {
        category = 'GithubRepo,
        owner = "earendil-works",
        repo = "pi",
      },
    } | Attrs,

  tests = {
    smoketest = standaloneTest "/usr/bin/pi --version",
    # With no /usr/share/pi/minimal the wrapper adds no flags.
    no_minimal_dir =
      {
        class = 'Standalone,
        test_deps = [bash-bootstrap],
        cmds = [
          ["/bin/bash", "-c", "set -e; test ! -d /usr/share/pi/minimal; /usr/bin/pi --version"],
        ],
      } | Test,
  },
} | BuildSpec
