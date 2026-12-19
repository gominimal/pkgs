#!/bin/bash
set -euo pipefail

dest="$OUTPUT_DIR/usr/share/pi/minimal"

mkdir -pv "$dest/skills"

# The extension reads primer.md and denial.md from its own directory, so the
# three files must stay together.
cp -v sandbox/pi/extension.ts "$dest/extension.ts"
cp -v sandbox/primer.md "$dest/primer.md"
cp -v sandbox/denial.md "$dest/denial.md"

# In-sandbox guidance only. The other skills in the repo are host-facing.
cp -Rv skills/minimal-sandbox "$dest/skills/minimal-sandbox"

# Pi loads these files through jiti and never executes them; normalise modes
# so the output does not depend on the archive.
find "$dest" -type d -exec chmod 755 {} +
find "$dest" -type f -exec chmod 644 {} +
