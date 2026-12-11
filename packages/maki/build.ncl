let { BuildSpec, Test, .. } = import "minimal.ncl" in
let bash-bootstrap = import "../bash-bootstrap/build.ncl" in
let maki-cli = import "../maki-cli/build.ncl" in

# This package names the Maki agent bundle. It builds nothing and owns no
# files; its runtime_deps are its entire content. The Minimal integration
# package joins runtime_deps when it exists.
{
  name = "maki",
  build_deps = [],
  runtime_deps = [
    maki-cli,
  ],
  cmd = "",
  outputs = {},

  tests = {
    agent_present =
      {
        class = 'Standalone,
        test_deps = [bash-bootstrap],
        cmds = [
          ["/bin/bash", "-c", "set -e; test -x /usr/bin/maki"],
        ],
      } | Test,
  },
} | BuildSpec
