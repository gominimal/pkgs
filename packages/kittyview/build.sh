#!/bin/sh
set -ex

export CC=gcc
export LD=gcc
export RUSTFLAGS="-C linker=gcc --remap-path-prefix=$(pwd)=/builddir --remap-path-prefix=$HOME/.cargo=/cargo"

cargo build --locked --release

mkdir -p $OUTPUT_DIR/usr/bin
cp target/release/kittyview $OUTPUT_DIR/usr/bin/
