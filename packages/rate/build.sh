#!/bin/sh
set -eu
export CC=gcc
export LD=gcc
export RUSTFLAGS="-C linker=gcc --remap-path-prefix=$(pwd)=/builddir --remap-path-prefix=$HOME/.cargo=/cargo"
# Only the checker; the workspace's proof utilities and sick-check aren't shipped.
cargo build --release --locked -p rate --bin rate
install -D -m 0755 target/release/rate "$OUTPUT_DIR/usr/bin/rate"
