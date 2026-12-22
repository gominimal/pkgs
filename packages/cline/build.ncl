let { BuildSpec, Test, .. } = import "minimal.ncl" in
let bash-bootstrap = import "../bash-bootstrap/build.ncl" in
let cline-cli = import "../cline-cli/build.ncl" in

# A metapackage that names the Cline agent bundle. It builds nothing and owns
# no files. The Minimal integration package joins runtime_deps when it exists.
{
  name = "cline",
  build_deps = [],
  runtime_deps = [
    cline-cli,
  ],
  cmd = "",
  outputs = {},

  tests = {
    binary_present =
      {
        class = 'Standalone,
        test_deps = [bash-bootstrap],
        cmds = [
          ["/bin/bash", "-c", "set -e; test -x /usr/bin/cline"],
        ],
      } | Test,
  },
} | BuildSpec
