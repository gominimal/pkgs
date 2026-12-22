let { BuildSpec, Test, .. } = import "minimal.ncl" in
let bash-bootstrap = import "../bash-bootstrap/build.ncl" in
let pi-coding-agent = import "../pi-coding-agent/build.ncl" in
let pi-coding-agent-minimal-plugin = import "../pi-coding-agent-minimal-plugin/build.ncl" in

# A metapackage: `min add --session pi` gets the agent and the Minimal session
# plugin. It builds nothing and owns no files. The plugin already depends on
# pi-coding-agent; naming both keeps this package's meaning independent of the
# plugin's internal dependency choices.
{
  name = "pi",
  build_deps = [],
  runtime_deps = [
    pi-coding-agent,
    pi-coding-agent-minimal-plugin,
  ],
  cmd = "",
  outputs = {},

  tests = {
    both_halves_present =
      {
        class = 'Standalone,
        test_deps = [bash-bootstrap],
        cmds = [
          ["/bin/bash", "-c", "set -e; test -x /usr/bin/pi; test -f /usr/share/pi/minimal/extension.ts"],
        ],
      } | Test,
  },
} | BuildSpec
