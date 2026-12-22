let { Attrs, BuildSpec, Local, OutputData, Source, Test, .. } = import "minimal.ncl" in
let base = import "../base/build.ncl" in
let base-build = import "../base-build/build.ncl" in
let pi-coding-agent = import "../pi-coding-agent/build.ncl" in

# No release tag of minimal-skills holds sandbox/pi yet, so the pin is a commit.
let commit = "a7d1e9462dcb91338403ba7c0ab141cc3ab1c37b" in
{
  name = "pi-coding-agent-minimal-plugin",

  build_deps = [
    { file = "build.sh" } | Local,
    {
      url = "https://github.com/gominimal/minimal-skills/archive/%{commit}.tar.gz",
      sha256 = "634c294db1b933cf5b9052061263200dda0cd0093280cb415b050c54604e55ea",
      extract = true,
      strip_prefix = "minimal-skills-%{commit}",
    } | Source,
    base-build,
  ],

  # The pi wrapper in pi-coding-agent passes /usr/share/pi/minimal to pi when
  # it exists. The extension runs inside pi's own node, so nothing else is
  # needed. The dependency points this way only.
  runtime_deps = [pi-coding-agent],

  cmd = "./build.sh",

  outputs = {
    extension = { glob = "usr/share/pi/minimal/*.ts" } | OutputData,
    text = { glob = "usr/share/pi/minimal/*.md" } | OutputData,
    skill = { glob = "usr/share/pi/minimal/skills/minimal-sandbox/**" } | OutputData,
  },

  attrs =
    {
      license_spdx = "MIT",
      source_provenance = {
        category = 'GithubRepo,
        owner = "gominimal",
        repo = "minimal-skills",
      },
    } | Attrs,

  tests = {
    layout_check =
      {
        class = 'Standalone,
        test_deps = [base],
        cmds = [
          ["/bin/bash", "-c", "set -e; d=/usr/share/pi/minimal; test -s $d/extension.ts; test -s $d/primer.md; test -s $d/denial.md; grep -q 'before_agent_start' $d/extension.ts; grep -q 'tool_result' $d/extension.ts; grep -q 'name: minimal-sandbox' $d/skills/minimal-sandbox/SKILL.md; test ! -e $d/skills/minimal-setup; test ! -x $d/extension.ts; test -x /usr/bin/pi; grep -q 'min_dir=/usr/share/pi/minimal' /usr/bin/pi; grep -q 'min_dir/extension.ts' /usr/bin/pi; grep -q 'min_dir/skills/minimal-sandbox' /usr/bin/pi"],
        ],
      } | Test,
    # The wrapper must see the subcommand behind --agent-dir. With the Minimal
    # flags injected, pi takes `list` as a prompt.
    subcommand_after_agent_dir =
      {
        class = 'Standalone,
        test_deps = [base],
        cmds = [
          ["/bin/bash", "-c", "set -e; d=$(mktemp -d); /usr/bin/pi --agent-dir $d list | grep -q 'No packages installed'"],
        ],
      } | Test,
  },
} | BuildSpec
