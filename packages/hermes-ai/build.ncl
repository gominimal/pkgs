let { BuildSpec, Test, .. } = import "minimal.ncl" in
let bash-bootstrap = import "../bash-bootstrap/build.ncl" in
let hermes-agent = import "../hermes-agent/build.ncl" in

# A metapackage: it names the Hermes agent bundle, builds nothing and owns no
# files. The Minimal integration package joins runtime_deps when it exists.
{
  name = "hermes-ai",
  build_deps = [],
  runtime_deps = [
    hermes-agent,
  ],
  cmd = "",
  outputs = {},

  tests = {
    agent_present =
      {
        class = 'Standalone,
        test_deps = [bash-bootstrap],
        cmds = [
          ["/bin/bash", "-c", "set -e; test -x /usr/bin/hermes"],
        ],
      } | Test,
  },
} | BuildSpec
