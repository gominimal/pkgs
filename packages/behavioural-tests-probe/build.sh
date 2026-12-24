#!/bin/bash
set -euo pipefail
mkdir -p "$OUTPUT_DIR/usr/share/behavioural-tests-probe"
echo probe > "$OUTPUT_DIR/usr/share/behavioural-tests-probe/probe"
