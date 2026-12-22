#!/bin/sh
set -e

tar -xof iana-etc-20261218.tar.gz
cd iana-etc-20261218

mkdir -p "$OUTPUT_DIR/etc"
cp services protocols "$OUTPUT_DIR/etc/"
