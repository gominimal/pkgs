let { Attrs, BuildSpec, Local, OutputData, Source, Test, .. } = import "minimal.ncl" in
let base = import "../base/build.ncl" in
let base-build = import "../base-build/build.ncl" in
let opencode-cli = import "../opencode-cli/build.ncl" in

# No release tag of minimal-skills holds the OpenCode files yet, so the pin is
# a commit.
let commit = "a7d1e9462dcb91338403ba7c0ab141cc3ab1c37b" in
{
  name = "opencode-cli-minimal-plugin",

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

  # OpenCode loads plugins and skills from /etc/opencode, so the files take
  # effect once opencode-cli is present. The dependency points this way only.
  runtime_deps = [opencode-cli],

  cmd = "./build.sh",

  outputs = {
    plugin = { glob = "etc/opencode/plugins/minimal-sandbox.ts" } | OutputData,
    skill = { glob = "etc/opencode/skills/minimal-sandbox/**" } | OutputData,
    text = { glob = "usr/share/opencode/minimal/*.md" } | OutputData,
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
          # The plugin reads primer.md and denial.md by absolute path, so both
          # must be present and non-empty. The skill is the in-sandbox one;
          # host-facing skills and the Claude hook files must not ship.
          ["/bin/bash", "-c", "set -e; test -s /etc/opencode/plugins/minimal-sandbox.ts; grep -qF 'minimal.sandbox' /etc/opencode/plugins/minimal-sandbox.ts; test -s /usr/share/opencode/minimal/primer.md; test -s /usr/share/opencode/minimal/denial.md; grep -q 'name: minimal-sandbox' /etc/opencode/skills/minimal-sandbox/SKILL.md; test ! -e /etc/opencode/skills/minimal-setup; test ! -e /etc/opencode/opencode.json; test ! -e /etc/opencode/hooks.json"],
        ],
      } | Test,
  },
} | BuildSpec
