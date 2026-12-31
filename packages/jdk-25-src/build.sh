#!/bin/sh
set -eu
mkdir -p "$OUTPUT_DIR/usr/lib/jvm/lib"
cp /usr/lib/jvm/lib/src.zip "$OUTPUT_DIR/usr/lib/jvm/lib/src.zip"
