let { Attrs, BuildSpec, Local, OutputData, Source, Test, .. } = import "minimal.ncl" in
let base = import "../base/build.ncl" in
let base-build = import "../base-build/build.ncl" in
let jq = import "../jq/build.ncl" in

# minimal-skills has no release tag that holds the codex files yet, so the pin
# is a commit. Move it to a tag archive once one does.
let commit = "a7d1e9462dcb91338403ba7c0ab141cc3ab1c37b" in
{
  name = "codex-cli-minimal-plugin",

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

  # The hooks and skill are read by codex-cli from /etc/codex, but this package
  # does not depend on it, so it builds and tests without the CLI's network
  # build. The codex metapackage brings the two together. The hook scripts are
  # bash and use grep, which base provides. With jq present, denial-triage.sh
  # parses the hook payload as JSON; its sed fallback gives up on a command
  # that contains a brace.
  runtime_deps = [base, jq],

  cmd = "./build.sh",

  outputs = {
    scripts = { glob = "usr/share/codex/minimal/*", allow_executable = true } | OutputData,
    hooks = { glob = "etc/codex/hooks.json" } | OutputData,
    skill = { glob = "etc/codex/skills/minimal-sandbox/**" } | OutputData,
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
        test_deps = [base, jq],
        cmds = [
          # Structural assertions: each event wired to the installed script
          # path, the scripts executable, the text files beside them, and only
          # the in-sandbox skill shipped.
          ["/bin/bash", "-c", "set -e; d=/usr/share/codex/minimal; h=/etc/codex/hooks.json; jq -e '.hooks.SessionStart[].hooks[] | select(.type == \"command\" and .command == \"/usr/share/codex/minimal/session-primer.sh\")' $h >/dev/null; jq -e '.hooks.PostToolUse[] | select(.matcher == \"Bash\") | .hooks[] | select(.type == \"command\" and .command == \"/usr/share/codex/minimal/denial-triage.sh\")' $h >/dev/null; test -x $d/session-primer.sh; test -x $d/denial-triage.sh; test -f $d/primer.md; test -f $d/denial.md; grep -q 'name: minimal-sandbox' /etc/codex/skills/minimal-sandbox/SKILL.md; test ! -e /etc/codex/skills/minimal-setup"],
        ],
      } | Test,
  },
} | BuildSpec
