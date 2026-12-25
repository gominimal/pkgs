#!/bin/sh
# Copied as it is from the llvm build dep (see build.ncl).
set -eu
mkdir -p "$OUTPUT_DIR/usr/bin"
cp -P /usr/bin/clangd "$OUTPUT_DIR/usr/bin/clangd"
[ -f "$OUTPUT_DIR/usr/bin/clangd" ] && [ ! -L "$OUTPUT_DIR/usr/bin/clangd" ] || {
  echo "ERROR: llvm's clangd is not a regular file" >&2
  exit 1
}
