#!/bin/bash
set -euo pipefail

plugins_dir="$OUTPUT_DIR/etc/opencode/plugins"
skills_dir="$OUTPUT_DIR/etc/opencode/skills"
text_dir="$OUTPUT_DIR/usr/share/opencode/minimal"

mkdir -pv "$plugins_dir" "$skills_dir" "$text_dir"

cp -v sandbox/opencode/plugins/minimal-sandbox.ts "$plugins_dir/minimal-sandbox.ts"

# The plugin names these two files by absolute path.
cp -v sandbox/primer.md "$text_dir/primer.md"
cp -v sandbox/denial.md "$text_dir/denial.md"

# In-sandbox guidance only. The other skills in the repo are host-facing.
cp -Rv skills/minimal-sandbox "$skills_dir/minimal-sandbox"
