#!/bin/sh
# Auto-bootstrapped from https://github.com/imsnif/bandwhich (0.23.1, rust) by pkgmgr import-wolfi.
set -eu
export CC=gcc
export LD=gcc
# Reproducibility (per minimal-repro's guide): strip absolute build
# paths (source dir + cargo registry) and disable incremental builds.
export RUSTFLAGS="-C linker=gcc --remap-path-prefix=$(pwd)=/builddir --remap-path-prefix=$HOME/.cargo=/cargo"
export CARGO_INCREMENTAL=0
# >>> pkgmgr lock-patch (generated; regenerate with `pkgmgr lock-patch bandwhich`, never edit)
# not floored (unreachable): crossbeam-epoch 0.9.18 RUSTSEC-2026-0204
# not floored (unreachable): openssl 0.10.66 RUSTSEC-2025-0004
# not floored (unreachable): openssl 0.10.66 RUSTSEC-2025-0022
# not floored (unreachable): openssl 0.10.66 RUSTSEC-2026-0463
# not floored (unreachable): openssl 0.10.66 RUSTSEC-2026-0473
# not floored (unreachable): openssl 0.10.66 RUSTSEC-2026-0474
# not floored (unreachable): openssl 0.10.66 RUSTSEC-2026-0475
# not floored (unreachable): openssl 0.10.66 RUSTSEC-2026-0476
# not floored (unreachable): openssl 0.10.66 RUSTSEC-2026-0477
# not floored (unreachable): openssl 0.10.66 RUSTSEC-2026-0478
# not floored (unreachable): openssl 0.10.66 RUSTSEC-2026-0479
# not floored (unreachable): zip 2.2.0 RUSTSEC-2025-0168
# not floored (unreachable): zip 2.2.0 RUSTSEC-2026-0367
# not floored (unreachable): zip 2.2.0 RUSTSEC-2026-0368
# not floored (unreachable): zip 2.2.0 RUSTSEC-2026-0369
# not floored (unreachable): zip 2.2.0 RUSTSEC-2026-0429
# not floored (unreachable): zip 2.2.0 RUSTSEC-2026-0545
# not floored (unreachable): zip 2.2.0 RUSTSEC-2026-0548
# not floored (unreachable): zstd 0.13.2 RUSTSEC-2026-0391
# not floored (unreachable): zstd-safe 7.2.1 RUSTSEC-2026-0395
# not floored (unreachable): zstd-safe 7.2.1 RUSTSEC-2026-0397
# not floored (unreachable): zstd-safe 7.2.1 RUSTSEC-2026-0399
# not floored (unreachable): zstd-safe 7.2.1 RUSTSEC-2026-0400
# not floored (unreachable): zstd-safe 7.2.1 RUSTSEC-2026-0401
# not floored (unreachable): zstd-safe 7.2.1 RUSTSEC-2026-0402
# not floored (unreachable): zstd-safe 7.2.1 RUSTSEC-2026-0403
# not floored (unreachable): zstd-safe 7.2.1 RUSTSEC-2026-0404
# not floored (unreachable): zstd-safe 7.2.1 RUSTSEC-2026-0406
# not floored (unreachable): zstd-sys 2.0.13+zstd.1.5.6 RUSTSEC-2026-0410
# security-floors-lock.patch is a cargo-resolved delta against upstream's Cargo.lock; it is
# only valid for the exact lock it was generated from.
echo "19a8ef7fe9093d2a409d8db2e1518e6bc8c8f2e57e90d5818fee0f1d3d38a077  Cargo.lock" | sha256sum -c --status - || {
  echo "ERROR: upstream Cargo.lock changed; run: pkgmgr lock-patch bandwhich" >&2
  exit 1
}
patch -Np1 -i ./security-floors-lock.patch
# Security floors (version-agnostic): no locked version below a fixed release.
if grep -A1 '^name = "anyhow"$' Cargo.lock | grep -qE '^version = "1[.]0[.](([0-9]|[1-9][0-9]|10[0-2])([-+][^"]*)?|103-[^"]*)"$'; then
  echo "ERROR: anyhow below its security floor 1.0.103 is in Cargo.lock (RUSTSEC-2026-0190)" >&2
  exit 1
fi
if grep -A1 '^name = "bytes"$' Cargo.lock | grep -qE '^version = "(1[.]11[.]((0)([-+][^"]*)?|1-[^"]*)|1[.]7[.][0-9]+([-+][^"]*)?)"$'; then
  echo "ERROR: bytes below its security floor 1.11.1 is in Cargo.lock (RUSTSEC-2026-0007)" >&2
  exit 1
fi
if grep -A1 '^name = "hashbrown"$' Cargo.lock | grep -qE '^version = "0[.]15[.]((0)([-+][^"]*)?|1-[^"]*)"$'; then
  echo "ERROR: hashbrown below its security floor 0.15.1 is in Cargo.lock (RUSTSEC-2024-0402)" >&2
  exit 1
fi
if grep -A1 '^name = "rand"$' Cargo.lock | grep -qE '^version = "0[.]8[.](([0-5])([-+][^"]*)?|6-[^"]*)"$'; then
  echo "ERROR: rand below its security floor 0.8.6 is in Cargo.lock (RUSTSEC-2026-0097)" >&2
  exit 1
fi
if grep -A1 '^name = "time"$' Cargo.lock | grep -qE '^version = "0[.]3[.](([0-9]|[1-3][0-9]|4[0-6])([-+][^"]*)?|47-[^"]*)"$'; then
  echo "ERROR: time below its security floor 0.3.47 is in Cargo.lock (RUSTSEC-2026-0009)" >&2
  exit 1
fi
if grep -A1 '^name = "tokio"$' Cargo.lock | grep -qE '^version = "(1[.]51[.](([0-5])([-+][^"]*)?|6-[^"]*)|1[.]40[.][0-9]+([-+][^"]*)?)"$'; then
  echo "ERROR: tokio below its security floor 1.51.6 is in Cargo.lock (RUSTSEC-2025-0023, RUSTSEC-2026-0386)" >&2
  exit 1
fi
if grep -A1 '^name = "url"$' Cargo.lock | grep -qE '^version = "2[.]5[.](([0-8])([-+][^"]*)?|9-[^"]*)"$'; then
  echo "ERROR: url below its security floor 2.5.9 is in Cargo.lock (RUSTSEC-2026-0592)" >&2
  exit 1
fi
# <<< pkgmgr lock-patch

cargo build --locked --release
mkdir -p "$OUTPUT_DIR/usr/bin"
cp "target/release/bandwhich" "$OUTPUT_DIR/usr/bin/"
