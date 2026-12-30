#!/bin/sh
set -ex
export CARGO_INCREMENTAL=0
export CC=gcc
export LD=gcc
export RUSTFLAGS="-C linker=gcc --remap-path-prefix=$(pwd)=/builddir --remap-path-prefix=$HOME/.cargo=/cargo"

# >>> pkgmgr lock-patch (generated; regenerate with `pkgmgr lock-patch cargo-nextest`, never edit)
# not floored (dev_only): crossbeam-epoch 0.9.18 RUSTSEC-2026-0204
# security-floors-lock.patch is a cargo-resolved delta against upstream's Cargo.lock; it is
# only valid for the exact lock it was generated from.
echo "eb52d0c6c8ba45bb24e6fa72c4167286dbac10383c3159f26cec00361d7952d1  Cargo.lock" | sha256sum -c --status - || {
  echo "ERROR: upstream Cargo.lock changed; run: pkgmgr lock-patch cargo-nextest" >&2
  exit 1
}
patch -Np1 -i ./security-floors-lock.patch
# Security floors (version-agnostic): no locked version below a fixed release.
if grep -A1 '^name = "curve25519-dalek"$' Cargo.lock | grep -qE '^version = "4[.]1[.](([0-3])([-+][^"]*)?|4-[^"]*)"$'; then
  echo "ERROR: curve25519-dalek below its security floor 4.1.4 is in Cargo.lock (RUSTSEC-2026-0620)" >&2
  exit 1
fi
if grep -A1 '^name = "h2"$' Cargo.lock | grep -qE '^version = "0[.]4[.](([0-9]|1[0-5])([-+][^"]*)?|16-[^"]*)"$'; then
  echo "ERROR: h2 below its security floor 0.4.16 is in Cargo.lock (RUSTSEC-2026-0258)" >&2
  exit 1
fi
if grep -A1 '^name = "memmap2"$' Cargo.lock | grep -qE '^version = "0[.]9[.](([0-9]|10)([-+][^"]*)?|11-[^"]*)"$'; then
  echo "ERROR: memmap2 below its security floor 0.9.11 is in Cargo.lock (RUSTSEC-2026-0186)" >&2
  exit 1
fi
if grep -A1 '^name = "url"$' Cargo.lock | grep -qE '^version = "2[.]5[.](([0-8])([-+][^"]*)?|9-[^"]*)"$'; then
  echo "ERROR: url below its security floor 2.5.9 is in Cargo.lock (RUSTSEC-2026-0592)" >&2
  exit 1
fi
if grep -A1 '^name = "webpki-root-certs"$' Cargo.lock | grep -qE '^version = "1[.]0[.](([0-9])([-+][^"]*)?|10-[^"]*)"$'; then
  echo "ERROR: webpki-root-certs below its security floor 1.0.10 is in Cargo.lock (RUSTSEC-2026-0383)" >&2
  exit 1
fi
if grep -A1 '^name = "zstd"$' Cargo.lock | grep -qE '^version = "0[.]14[.](([0-2])([-+][^"]*)?|3-[^"]*)"$'; then
  echo "ERROR: zstd below its security floor 0.14.3 is in Cargo.lock (RUSTSEC-2026-0391)" >&2
  exit 1
fi
if grep -A1 '^name = "zstd-safe"$' Cargo.lock | grep -qE '^version = "(8[.]2[.]0-[^"]*|8[.](0|1)[.][0-9]+([-+][^"]*)?)"$'; then
  echo "ERROR: zstd-safe below its security floor 8.2.0 is in Cargo.lock (RUSTSEC-2026-0395, RUSTSEC-2026-0396, RUSTSEC-2026-0397, RUSTSEC-2026-0398, RUSTSEC-2026-0399, RUSTSEC-2026-0400, RUSTSEC-2026-0401, RUSTSEC-2026-0402, RUSTSEC-2026-0403, RUSTSEC-2026-0404, RUSTSEC-2026-0405, RUSTSEC-2026-0406)" >&2
  exit 1
fi
if grep -A1 '^name = "zstd-sys"$' Cargo.lock | grep -qE '^version = "2[.]1[.](([0-1])([-+][^"]*)?|2-[^"]*)"$'; then
  echo "ERROR: zstd-sys below its security floor 2.1.2 is in Cargo.lock (RUSTSEC-2026-0410)" >&2
  exit 1
fi
if grep -A1 '^name = "anyhow"$' Cargo.lock | grep -qE '^version = "1[.]0[.](([0-9]|[1-9][0-9]|10[0-2])([-+][^"]*)?|103-[^"]*)"$'; then
  echo "ERROR: anyhow below its security floor 1.0.103 is in Cargo.lock (RUSTSEC-2026-0190)" >&2
  exit 1
fi
if grep -A1 '^name = "rustix"$' Cargo.lock | grep -qE '^version = "(1[.]1[.](([0-5])([-+][^"]*)?|6-[^"]*)|1[.]0[.][0-9]+([-+][^"]*)?)"$'; then
  echo "ERROR: rustix below its security floor 1.1.6 is in Cargo.lock (RUSTSEC-2026-0486)" >&2
  exit 1
fi
if grep -A1 '^name = "serde_json"$' Cargo.lock | grep -qE '^version = "1[.]0[.](([0-9]|[1-9][0-9]|1[0-4][0-9]|15[0-6])([-+][^"]*)?|157-[^"]*)"$'; then
  echo "ERROR: serde_json below its security floor 1.0.157 is in Cargo.lock (RUSTSEC-2026-0649, RUSTSEC-2026-0650, RUSTSEC-2026-0659)" >&2
  exit 1
fi
# <<< pkgmgr lock-patch

# default-no-update is upstream's recommended feature set for distributors:
# drops the self-update machinery (and its network/TLS deps) that makes no
# sense for a package-managed binary.
cargo build --release --locked -p cargo-nextest --no-default-features --features default-no-update

mkdir -p $OUTPUT_DIR/usr/bin
cp target/release/cargo-nextest $OUTPUT_DIR/usr/bin
