let { BuildSpec, Test, .. } = import "minimal.ncl" in
let bash-bootstrap = import "../bash-bootstrap/build.ncl" in
let codex-cli = import "../codex-cli/build.ncl" in

# A metapackage: `codex` names the agent bundle. It builds nothing and owns no
# files; its runtime_deps are its entire content. The Minimal integration
# package joins runtime_deps when it exists.
{
  name = "codex",
  build_deps = [],
  runtime_deps = [
    codex-cli,
  ],
  cmd = "",
  outputs = {},

  tests = {
    cli_present =
      {
        class = 'Standalone,
        test_deps = [bash-bootstrap],
        cmds = [
          ["/bin/bash", "-c", "set -e; test -x /usr/bin/codex"],
        ],
      } | Test,
  },
} | BuildSpec
