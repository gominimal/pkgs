#!/bin/sh
set -ex

V="${MINIMAL_ARG_VERSION:?build.ncl forwards version}"
# The crates.io .crate, not the GitHub tag archive: upstream does not commit a
# Cargo.lock, and the published crate carries the one `cargo publish` resolved,
# so --locked builds exactly the tree upstream released.
tar -xzof "cargo-llvm-cov-$V.crate"
cd "cargo-llvm-cov-$V"

export CC=gcc
export LD=gcc
export CARGO_INCREMENTAL=0
export RUSTFLAGS="-C linker=gcc --remap-path-prefix=$(pwd)=/builddir --remap-path-prefix=$HOME/.cargo=/cargo"

# >>> pkgmgr lock-patch (generated; regenerate with `pkgmgr lock-patch cargo-llvm-cov`, never edit)
# security-floors-lock.patch is a cargo-resolved delta against upstream's Cargo.lock; it is
# only valid for the exact lock it was generated from.
echo "d1329ecfcc4a6482364af9bb0425925e9d1ab12a628ccd1732dc1e72d2797476  Cargo.lock" | sha256sum -c --status - || {
  echo "ERROR: upstream Cargo.lock changed; run: pkgmgr lock-patch cargo-llvm-cov" >&2
  exit 1
}
patch -Np1 -i ../security-floors-lock.patch
# Security floors (version-agnostic): no locked version below a fixed release.
if grep -A1 '^name = "serde_json"$' Cargo.lock | grep -qE '^version = "1[.]0[.](([0-9]|[1-9][0-9]|1[0-4][0-9]|15[0-6])([-+][^"]*)?|157-[^"]*)"$'; then
  echo "ERROR: serde_json below its security floor 1.0.157 is in Cargo.lock (RUSTSEC-2026-0649, RUSTSEC-2026-0650, RUSTSEC-2026-0659)" >&2
  exit 1
fi
# <<< pkgmgr lock-patch

cargo build --release --locked --bin cargo-llvm-cov

install -D -m 0755 target/release/cargo-llvm-cov "$OUTPUT_DIR/usr/bin/cargo-llvm-cov"
