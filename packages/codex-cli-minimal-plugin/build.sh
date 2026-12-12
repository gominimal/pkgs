#!/bin/bash
set -euo pipefail

share_dir="$OUTPUT_DIR/usr/share/codex/minimal"
etc_dir="$OUTPUT_DIR/etc/codex"

mkdir -pv "$share_dir" "$etc_dir/skills"

# Each hook script reads primer.md or denial.md from its own directory, so the
# scripts and the text files install side by side.
install -v -m 0755 sandbox/session-primer.sh "$share_dir/session-primer.sh"
install -v -m 0755 sandbox/denial-triage.sh "$share_dir/denial-triage.sh"
install -v -m 0644 sandbox/primer.md "$share_dir/primer.md"
install -v -m 0644 sandbox/denial.md "$share_dir/denial.md"

# Codex reads system hooks from /etc/codex/hooks.json and machine-wide skills
# from /etc/codex/skills.
install -v -m 0644 sandbox/codex/hooks.json "$etc_dir/hooks.json"

# In-sandbox guidance only. The other skills in the repo are host-facing and
# teach commands that do not exist inside a sandbox, so they are not shipped.
cp -Rv skills/minimal-sandbox "$etc_dir/skills/minimal-sandbox"
