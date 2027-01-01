let { Attrs, BuildSpec, Local, OutputData, Source, Test, .. } = import "minimal.ncl" in
let base = import "../base/build.ncl" in
let base-build = import "../base-build/build.ncl" in
let claude-code = import "../claude-code/build.ncl" in
let jq = import "../jq/build.ncl" in

let version = "0.8.0" in
{
  name = "claude-code-minimal-plugin",

  build_deps = [
    { file = "build.sh" } | Local,
    {
      url = "https://github.com/gominimal/minimal-skills/archive/refs/tags/v%{version}.tar.gz",
      sha256 = "4638794f74e14de621f9a00f888afac02c93c37e3cab901e8779e8c14232d477",
      extract = true,
      # GitHub drops the leading `v` from the tag when naming the archive's
      # top-level directory, so this is the bare version, not the tag.
      strip_prefix = "minimal-skills-%{version}",
    } | Source,
    base-build,
  ],

  # The plugin is only meaningful alongside claude-code, whose /usr/bin/claude
  # wrapper picks up /usr/share/claude/plugins/minimal when it exists. The
  # dependency points this way only — claude-code does not depend on us.
  runtime_deps = [claude-code],

  cmd = "./build.sh",
  build_args = { include version },

  outputs = {
    plugin = { glob = "usr/share/claude/plugins/minimal/**", allow_executable = true } | OutputData,
  },

  attrs =
    {
      upstream_version = version,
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
          # The assembled plugin tree: manifest, hooks wiring, both hook
          # scripts executable, and the in-sandbox skill. Host-facing skills
          # must NOT be shipped. The hook assertions are structural — a
          # substring match would still pass if an event invoked the wrong
          # script.
          ["/bin/bash", "-c", "set -e; d=/usr/share/claude/plugins/minimal; test -f $d/.claude-plugin/plugin.json; grep -q '\"name\": \"minimal\"' $d/.claude-plugin/plugin.json; grep -q '\"version\": \"%{version}\"' $d/.claude-plugin/plugin.json; test -f $d/hooks/hooks.json; jq -e '.hooks.SessionStart[].hooks[] | select(.command == \"${CLAUDE_PLUGIN_ROOT}/hooks/session-primer.sh\")' $d/hooks/hooks.json >/dev/null; jq -e '.hooks.PostToolUse[] | select(.matcher == \"Bash\") | .hooks[] | select(.command == \"${CLAUDE_PLUGIN_ROOT}/hooks/denial-triage.sh\")' $d/hooks/hooks.json >/dev/null; test -x $d/hooks/session-primer.sh; test -x $d/hooks/denial-triage.sh; grep -q 'name: minimal-sandbox' $d/skills/minimal-sandbox/SKILL.md; test ! -e $d/skills/minimal-setup"],
        ],
      } | Test,
    # A hook script that cannot read its text file exits 0 and adds no context,
    # so run both and look for the text. The override stands in for
    # /usr/bin/min, which exists only in a Minimal sandbox.
    hooks_emit_context =
      {
        class = 'Standalone,
        test_deps = [base, jq],
        cmds = [
          ["/bin/bash", "-c", "set -euo pipefail; export MINIMAL_SANDBOX_MIN_PATH=/bin/bash; h=/usr/share/claude/plugins/minimal/hooks; $h/session-primer.sh | jq -e --rawfile t $h/primer.md '.hookSpecificOutput | .hookEventName == \"SessionStart\" and .additionalContext == ($t | rtrimstr(\"\\n\"))'; echo '{\"hook_event_name\":\"PostToolUseFailure\",\"error\":\"foo: command not found\"}' | $h/denial-triage.sh | jq -e --rawfile t $h/denial.md '.hookSpecificOutput | .hookEventName == \"PostToolUseFailure\" and .additionalContext == ($t | rtrimstr(\"\\n\"))'"],
        ],
      } | Test,
  },
} | BuildSpec
