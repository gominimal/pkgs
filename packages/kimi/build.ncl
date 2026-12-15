let { BuildSpec, Test, .. } = import "minimal.ncl" in
let bash-bootstrap = import "../bash-bootstrap/build.ncl" in
let kimi-code = import "../kimi-code/build.ncl" in

# The package names the Kimi agent bundle. It builds nothing and owns no files;
# runtime_deps is its entire content. The Minimal integration package joins
# runtime_deps when it exists.
{
  name = "kimi",
  build_deps = [],
  runtime_deps = [kimi-code],
  cmd = "",
  outputs = {},

  tests = {
    launcher_present =
      {
        class = 'Standalone,
        test_deps = [bash-bootstrap],
        cmds = [
          ["/bin/bash", "-c", "set -e; test -x /usr/bin/kimi"],
        ],
      } | Test,
  },
} | BuildSpec
