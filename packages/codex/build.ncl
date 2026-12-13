let { BuildSpec, Test, .. } = import "minimal.ncl" in
let bash-bootstrap = import "../bash-bootstrap/build.ncl" in
let codex-cli = import "../codex-cli/build.ncl" in
let codex-cli-minimal-plugin = import "../codex-cli-minimal-plugin/build.ncl" in

# A metapackage: `codex` names the agent bundle, the CLI plus the Minimal
# session wiring. It builds nothing and owns no files; its runtime_deps are its
# entire content.
{
  name = "codex",
  build_deps = [],
  runtime_deps = [
    codex-cli,
    codex-cli-minimal-plugin,
  ],
  cmd = "",
  outputs = {},

  tests = {
    # Both halves arrive together: the launcher, and the hooks file Codex
    # reads from /etc/codex.
    both_halves_present =
      {
        class = 'Standalone,
        test_deps = [bash-bootstrap],
        cmds = [
          ["/bin/bash", "-c", "set -e; test -x /usr/bin/codex; test -f /etc/codex/hooks.json; test -x /usr/share/codex/minimal/session-primer.sh"],
        ],
      } | Test,
  },
} | BuildSpec
