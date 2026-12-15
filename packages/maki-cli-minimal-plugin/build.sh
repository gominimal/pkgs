#!/bin/bash
set -euo pipefail

# Maki has no plugin path. The maki-cli wrapper appends this primer to the
# system prompt when the file exists.
install -Dm644 -v sandbox/primer.md "$OUTPUT_DIR/usr/share/maki/minimal/primer.md"
