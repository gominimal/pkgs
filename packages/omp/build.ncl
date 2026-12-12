let { BuildSpec, Test, .. } = import "minimal.ncl" in
let bash-bootstrap = import "../bash-bootstrap/build.ncl" in
let oh-my-pi = import "../oh-my-pi/build.ncl" in

# A metapackage: the package names the omp agent bundle. It builds nothing and
# owns no files; runtime_deps is its entire content. The Minimal integration
# package joins runtime_deps when it exists.
{
  name = "omp",
  build_deps = [],
  runtime_deps = [
    oh-my-pi,
  ],
  cmd = "",
  outputs = {},

  tests = {
    binary_present =
      {
        class = 'Standalone,
        test_deps = [bash-bootstrap],
        cmds = [
          ["/bin/bash", "-c", "set -e; test -x /usr/bin/omp"],
        ],
      } | Test,
  },
} | BuildSpec
