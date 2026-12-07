#!/bin/sh
set -eu
version="$MINIMAL_ARG_VERSION"
grep -qx "version = \"$version\"" vest/Cargo.toml

tar -xof "vest-vendor-$version.tar.gz"
mkdir -p .cargo
cat >> .cargo/config.toml <<'CFG'

[source.crates-io]
replace-with = "vendored-sources"

[source.vendored-sources]
directory = "vendor"
CFG

export CC=gcc
export CARGO_HOME="$(pwd)/.cargo-home"
export CARGO_NET_OFFLINE=true
export RUSTFLAGS="-C linker=gcc --remap-path-prefix=$(pwd)=/builddir"
# Only the DSL compiler; vest_lib is a library that projects take from crates.io.
cargo build --release --locked --offline -p vest --bin vest
install -D -m 0755 target/release/vest "$OUTPUT_DIR/usr/bin/vest"
