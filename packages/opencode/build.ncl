let { BuildSpec, Test, .. } = import "minimal.ncl" in
let bash-bootstrap = import "../bash-bootstrap/build.ncl" in
let opencode-cli = import "../opencode-cli/build.ncl" in
let opencode-cli-minimal-plugin = import "../opencode-cli-minimal-plugin/build.ncl" in

# A metapackage that names the opencode agent bundle. It builds nothing and
# owns no files.
{
  name = "opencode",
  build_deps = [],
  runtime_deps = [
    opencode-cli,
    opencode-cli-minimal-plugin,
  ],
  cmd = "",
  outputs = {},

  tests = {
    both_halves_present =
      {
        class = 'Standalone,
        test_deps = [bash-bootstrap],
        cmds = [
          ["/bin/bash", "-c", "set -e; test -x /usr/bin/opencode; test -f /etc/opencode/plugins/minimal-sandbox.ts"],
        ],
      } | Test,
  },
} | BuildSpec
