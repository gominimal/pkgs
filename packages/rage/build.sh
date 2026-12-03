#!/bin/sh
set -ex
export CC=gcc
export LD=gcc
export RUSTFLAGS="-C linker=gcc --remap-path-prefix=$(pwd)=/builddir --remap-path-prefix=$HOME/.cargo=/cargo"

# rust-toolchain.toml pins 1.87.0 (the MSRV) for rustup users; we have no
# rustup, so cargo uses our rust. rage-mount (the mount feature) needs FUSE
# and isn't built.
cargo build --release --locked -p rage --bin rage --bin rage-keygen

mkdir -p $OUTPUT_DIR/usr/bin
install -m 755 target/release/rage $OUTPUT_DIR/usr/bin/rage
install -m 755 target/release/rage-keygen $OUTPUT_DIR/usr/bin/rage-keygen
