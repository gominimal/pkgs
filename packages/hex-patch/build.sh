#!/bin/sh
set -ex
export CARGO_INCREMENTAL=0
export CC=gcc
export LD=gcc
export RUSTFLAGS="-C linker=gcc --remap-path-prefix=$(pwd)=/builddir --remap-path-prefix=$HOME/.cargo=/cargo -C codegen-units=1"
export CONST_RANDOM_SEED=0   # pin ahash/const-random compile-time seed

# >>> pkgmgr lock-patch (generated; regenerate with `pkgmgr lock-patch hex-patch`, never edit)
# not floored (unreachable): pageant 0.2.0 GHSA-662x-8wvj-2276
# not floored (unreachable): pageant 0.2.0 GHSA-g4mp-vgx3-xrvm
# security-floors-lock.patch is a cargo-resolved delta against upstream's Cargo.lock; it is
# only valid for the exact lock it was generated from.
echo "5e4f61e6542fbbc65ec22af448f0825690379c7bda317ad494edd0eff63e2d72  Cargo.lock" | sha256sum -c --status - || {
  echo "ERROR: upstream Cargo.lock changed; run: pkgmgr lock-patch hex-patch" >&2
  exit 1
}
patch -Np1 -i ./security-floors-lock.patch
# Security floors (version-agnostic): no locked version below a fixed release.
if grep -A1 '^name = "anyhow"$' Cargo.lock | grep -qE '^version = "1[.]0[.](([0-9]|[1-9][0-9]|10[0-2])([-+][^"]*)?|103-[^"]*)"$'; then
  echo "ERROR: anyhow below its security floor 1.0.103 is in Cargo.lock (RUSTSEC-2026-0190)" >&2
  exit 1
fi
if grep -A1 '^name = "crossbeam-epoch"$' Cargo.lock | grep -qE '^version = "0[.]9[.](([0-9]|1[0-9])([-+][^"]*)?|20-[^"]*)"$'; then
  echo "ERROR: crossbeam-epoch below its security floor 0.9.20 is in Cargo.lock (RUSTSEC-2026-0204)" >&2
  exit 1
fi
if grep -A1 '^name = "crypto-bigint"$' Cargo.lock | grep -qE '^version = "0[.]7[.](([0-5])([-+][^"]*)?|6-[^"]*)"$'; then
  echo "ERROR: crypto-bigint below its security floor 0.7.6 is in Cargo.lock (RUSTSEC-2026-0387)" >&2
  exit 1
fi
if grep -A1 '^name = "curve25519-dalek"$' Cargo.lock | grep -qE '^version = "(5[.]1[.]0-[^"]*|5[.]0[.][0-9]+([-+][^"]*)?)"$'; then
  echo "ERROR: curve25519-dalek below its security floor 5.1.0 is in Cargo.lock (RUSTSEC-2026-0620)" >&2
  exit 1
fi
if grep -A1 '^name = "lru"$' Cargo.lock | grep -qE '^version = "0[.]18[.](([0-1])([-+][^"]*)?|2-[^"]*)"$'; then
  echo "ERROR: lru below its security floor 0.18.2 is in Cargo.lock (RUSTSEC-2026-0253)" >&2
  exit 1
fi
if grep -A1 '^name = "p521"$' Cargo.lock | grep -qE '^version = "0[.]14[.]((0)([-+][^"]*)?|1-[^"]*)"$'; then
  echo "ERROR: p521 below its security floor 0.14.1 is in Cargo.lock (RUSTSEC-2026-0662)" >&2
  exit 1
fi
if grep -A1 '^name = "rustix"$' Cargo.lock | grep -qE '^version = "1[.]1[.](([0-5])([-+][^"]*)?|6-[^"]*)"$'; then
  echo "ERROR: rustix below its security floor 1.1.6 is in Cargo.lock (RUSTSEC-2026-0486)" >&2
  exit 1
fi
if grep -A1 '^name = "ruzstd"$' Cargo.lock | grep -qE '^version = "0[.]9[.]((0)([-+][^"]*)?|1-[^"]*)"$'; then
  echo "ERROR: ruzstd below its security floor 0.9.1 is in Cargo.lock (RUSTSEC-2026-0344)" >&2
  exit 1
fi
if grep -A1 '^name = "serde_json"$' Cargo.lock | grep -qE '^version = "1[.]0[.](([0-9]|[1-9][0-9]|1[0-4][0-9]|15[0-6])([-+][^"]*)?|157-[^"]*)"$'; then
  echo "ERROR: serde_json below its security floor 1.0.157 is in Cargo.lock (RUSTSEC-2026-0649, RUSTSEC-2026-0650, RUSTSEC-2026-0659)" >&2
  exit 1
fi
# <<< pkgmgr lock-patch

cargo build --release --locked

mkdir -p $OUTPUT_DIR/usr/bin
ls -lah target/release
cp target/release/hex-patch $OUTPUT_DIR/usr/bin
