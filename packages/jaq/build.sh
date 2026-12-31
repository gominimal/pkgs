#!/bin/sh
set -ex
export CARGO_INCREMENTAL=0
export CC=gcc
export LD=gcc
export RUSTFLAGS="-C linker=gcc"

cargo build --locked --release

mkdir -p $OUTPUT_DIR/usr/bin
ls -lah target/release
cp target/release/jaq $OUTPUT_DIR/usr/bin
