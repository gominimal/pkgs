let { BuildSpec, Test, .. } = import "minimal.ncl" in
let bash-bootstrap = import "../bash-bootstrap/build.ncl" in
let pi-coding-agent = import "../pi-coding-agent/build.ncl" in

# A metapackage: the package names the Pi agent bundle. It builds nothing and
# owns no files. The Minimal integration package joins runtime_deps when it
# exists.
{
  name = "pi",
  build_deps = [],
  runtime_deps = [
    pi-coding-agent,
  ],
  cmd = "",
  outputs = {},

  tests = {
    agent_present =
      {
        class = 'Standalone,
        test_deps = [bash-bootstrap],
        cmds = [
          ["/bin/bash", "-c", "set -e; test -x /usr/bin/pi"],
        ],
      } | Test,
  },
} | BuildSpec
