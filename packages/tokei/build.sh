#!/bin/sh
# Auto-bootstrapped from https://github.com/XAMPPRocky/tokei (14.0.0, rust) by pkgmgr import-wolfi.
set -eu
export CC=gcc
export LD=gcc
# Reproducibility (per minimal-repro's guide): strip absolute build
# paths (source dir + cargo registry) and disable incremental builds.
export RUSTFLAGS="-C linker=gcc --remap-path-prefix=$(pwd)=/builddir --remap-path-prefix=$HOME/.cargo=/cargo"
export CARGO_INCREMENTAL=0
# >>> pkgmgr lock-patch (generated; regenerate with `pkgmgr lock-patch tokei`, never edit)
# not floored (dev_only): git2 0.19.0 RUSTSEC-2026-0008
# not floored (dev_only): git2 0.19.0 RUSTSEC-2026-0183
# not floored (dev_only): git2 0.19.0 RUSTSEC-2026-0184
# not floored (dev_only): idna 0.5.0 RUSTSEC-2024-0421
# not floored (dev_only): libz-sys 1.1.19 RUSTSEC-2026-0418
# not floored (dev_only): url 2.5.2 RUSTSEC-2026-0592
# security-floors-lock.patch is a cargo-resolved delta against upstream's Cargo.lock; it is
# only valid for the exact lock it was generated from.
echo "99552aa36b2763e9662aa36a783e6a010f90dae794f796659eeb721d2cb99000  Cargo.lock" | sha256sum -c --status - || {
  echo "ERROR: upstream Cargo.lock changed; run: pkgmgr lock-patch tokei" >&2
  exit 1
}
patch -Np1 -i ./security-floors-lock.patch
# Security floors (version-agnostic): no locked version below a fixed release.
if grep -A1 '^name = "crossbeam-channel"$' Cargo.lock | grep -qE '^version = "0[.]5[.](([0-9]|1[0-4])([-+][^"]*)?|15-[^"]*)"$'; then
  echo "ERROR: crossbeam-channel below its security floor 0.5.15 is in Cargo.lock (RUSTSEC-2025-0024)" >&2
  exit 1
fi
if grep -A1 '^name = "crossbeam-epoch"$' Cargo.lock | grep -qE '^version = "0[.]9[.](([0-9]|1[0-9])([-+][^"]*)?|20-[^"]*)"$'; then
  echo "ERROR: crossbeam-epoch below its security floor 0.9.20 is in Cargo.lock (RUSTSEC-2026-0204)" >&2
  exit 1
fi
if grep -A1 '^name = "memmap2"$' Cargo.lock | grep -qE '^version = "0[.]9[.](([0-9]|10)([-+][^"]*)?|11-[^"]*)"$'; then
  echo "ERROR: memmap2 below its security floor 0.9.11 is in Cargo.lock (RUSTSEC-2026-0186)" >&2
  exit 1
fi
if grep -A1 '^name = "rand"$' Cargo.lock | grep -qE '^version = "0[.]8[.](([0-5])([-+][^"]*)?|6-[^"]*)"$'; then
  echo "ERROR: rand below its security floor 0.8.6 is in Cargo.lock (RUSTSEC-2026-0097)" >&2
  exit 1
fi
if grep -A1 '^name = "serde_json"$' Cargo.lock | grep -qE '^version = "1[.]0[.](([0-9]|[1-9][0-9]|1[0-4][0-9]|15[0-6])([-+][^"]*)?|157-[^"]*)"$'; then
  echo "ERROR: serde_json below its security floor 1.0.157 is in Cargo.lock (RUSTSEC-2026-0650, RUSTSEC-2026-0659)" >&2
  exit 1
fi
# <<< pkgmgr lock-patch

cargo build --locked --release
mkdir -p "$OUTPUT_DIR/usr/bin"
cp "target/release/tokei" "$OUTPUT_DIR/usr/bin/"
