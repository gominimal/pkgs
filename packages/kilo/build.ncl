let { BuildSpec, Test, .. } = import "minimal.ncl" in
let bash-bootstrap = import "../bash-bootstrap/build.ncl" in
let kilocode-cli = import "../kilocode-cli/build.ncl" in

# A metapackage: it names the Kilo agent bundle, builds nothing and owns no
# files. The Minimal integration package joins runtime_deps when it exists.
{
  name = "kilo",
  build_deps = [],
  runtime_deps = [
    kilocode-cli,
  ],
  cmd = "",
  outputs = {},

  tests = {
    binary_present =
      {
        class = 'Standalone,
        test_deps = [bash-bootstrap],
        cmds = [
          ["/bin/bash", "-c", "set -e; test -x /usr/bin/kilo"],
        ],
      } | Test,
  },
} | BuildSpec
