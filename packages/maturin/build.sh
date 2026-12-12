#!/bin/sh
set -eu

export CC=gcc
export LD=gcc
export RUSTFLAGS="-C linker=gcc --remap-path-prefix=$(pwd)=/builddir --remap-path-prefix=$HOME/.cargo=/cargo"

cargo build --release --locked

mkdir -p "$OUTPUT_DIR/usr/bin"
cp target/release/maturin "$OUTPUT_DIR/usr/bin/maturin"

SITE="$OUTPUT_DIR/usr/lib/python$(python3 -c 'import sys; print("%d.%d" % sys.version_info[:2])')/site-packages"
mkdir -p "$SITE"
cp -r maturin "$SITE/maturin"
rm -f "$SITE/maturin/bootstrap.py"
rm -rf "$SITE/maturin/__pycache__"
