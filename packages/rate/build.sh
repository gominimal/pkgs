#!/bin/sh
set -eu
export CC=gcc
export LD=gcc
export RUSTFLAGS="-C linker=gcc --remap-path-prefix=$(pwd)=/builddir --remap-path-prefix=$HOME/.cargo=/cargo"
# >>> pkgmgr lock-patch (generated; regenerate with `pkgmgr lock-patch rate`, never edit)
# not floored (exception_exists): atty 0.2.14 RUSTSEC-2021-0145
# security-floors-lock.patch is a cargo-resolved delta against upstream's Cargo.lock; it is
# only valid for the exact lock it was generated from.
echo "c96657fb98930f296a5078d89900602cdbb05244d7b23aea1b8c8cf941246e00  Cargo.lock" | sha256sum -c --status - || {
  echo "ERROR: upstream Cargo.lock changed; run: pkgmgr lock-patch rate" >&2
  exit 1
}
patch -Np1 -i ./security-floors-lock.patch
# Security floors (version-agnostic): no locked version below a fixed release.
if grep -A1 '^name = "bzip2"$' Cargo.lock | grep -qE '^version = "0[.]4[.](([0-3])([-+][^"]*)?|4-[^"]*)"$'; then
  echo "ERROR: bzip2 below its security floor 0.4.4 is in Cargo.lock (RUSTSEC-2023-0004)" >&2
  exit 1
fi
if grep -A1 '^name = "lz4"$' Cargo.lock | grep -qE '^version = "(1[.]25[.]0-[^"]*|1[.](23|24)[.][0-9]+([-+][^"]*)?)"$'; then
  echo "ERROR: lz4 below its security floor 1.25.0 is in Cargo.lock (RUSTSEC-2022-0051)" >&2
  exit 1
fi
if grep -A1 '^name = "lz4-sys"$' Cargo.lock | grep -qE '^version = "1[.]9[.](([0-3])([-+][^"]*)?|4-[^"]*)"$'; then
  echo "ERROR: lz4-sys below its security floor 1.9.4 is in Cargo.lock (RUSTSEC-2022-0051)" >&2
  exit 1
fi
# <<< pkgmgr lock-patch

# Only the checker; the workspace's proof utilities and sick-check aren't shipped.
cargo build --release --locked -p rate --bin rate
install -D -m 0755 target/release/rate "$OUTPUT_DIR/usr/bin/rate"
