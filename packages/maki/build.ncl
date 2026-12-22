let { BuildSpec, Test, .. } = import "minimal.ncl" in
let bash-bootstrap = import "../bash-bootstrap/build.ncl" in
let maki-cli = import "../maki-cli/build.ncl" in
let maki-cli-minimal-plugin = import "../maki-cli-minimal-plugin/build.ncl" in

# This package names the Maki agent bundle. It builds nothing and owns no
# files; its runtime_deps are its entire content.
{
  name = "maki",
  build_deps = [],
  runtime_deps = [
    maki-cli,
    maki-cli-minimal-plugin,
  ],
  cmd = "",
  outputs = {},

  tests = {
    both_halves_present =
      {
        class = 'Standalone,
        test_deps = [bash-bootstrap],
        cmds = [
          ["/bin/bash", "-c", "set -e; test -x /usr/bin/maki; test -s /usr/share/maki/minimal/primer.md"],
        ],
      } | Test,
  },
} | BuildSpec
