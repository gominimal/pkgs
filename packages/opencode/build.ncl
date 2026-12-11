let { BuildSpec, Test, .. } = import "minimal.ncl" in
let bash-bootstrap = import "../bash-bootstrap/build.ncl" in
let opencode-cli = import "../opencode-cli/build.ncl" in

# A metapackage that names the opencode agent bundle. It builds nothing and
# owns no files. The Minimal integration package joins runtime_deps when it
# exists.
{
  name = "opencode",
  build_deps = [],
  runtime_deps = [
    opencode-cli,
  ],
  cmd = "",
  outputs = {},

  tests = {
    cli_present =
      {
        class = 'Standalone,
        test_deps = [bash-bootstrap],
        cmds = [
          ["/bin/bash", "-c", "set -e; test -x /usr/bin/opencode"],
        ],
      } | Test,
  },
} | BuildSpec
