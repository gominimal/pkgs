#!/bin/sh
set -ex
export CC=gcc
export LD=gcc
export RUSTFLAGS="-C linker=gcc"

# >>> pkgmgr lock-patch (generated; regenerate with `pkgmgr lock-patch eza`, never edit)
# not floored (unreachable): anyhow 1.0.101 RUSTSEC-2026-0190
# not floored (unreachable): serde_json 1.0.149 RUSTSEC-2026-0649
# not floored (unreachable): serde_json 1.0.149 RUSTSEC-2026-0650
# not floored (unreachable): serde_json 1.0.149 RUSTSEC-2026-0659
# security-floors-lock.patch is a cargo-resolved delta against upstream's Cargo.lock; it is
# only valid for the exact lock it was generated from.
echo "0129ecd4d40b5a511c5f8ce81852171719678509ac942ea42ca9998525431ce2  Cargo.lock" | sha256sum -c --status - || {
  echo "ERROR: upstream Cargo.lock changed; run: pkgmgr lock-patch eza" >&2
  exit 1
}
patch -Np1 -i ./security-floors-lock.patch
# Security floors (version-agnostic): no locked version below a fixed release.
if grep -A1 '^name = "libz-sys"$' Cargo.lock | grep -qE '^version = "1[.]1[.](([0-9]|[1-2][0-9]|30)([-+][^"]*)?|31-[^"]*)"$'; then
  echo "ERROR: libz-sys below its security floor 1.1.31 is in Cargo.lock (RUSTSEC-2026-0418)" >&2
  exit 1
fi
if grep -A1 '^name = "rustix"$' Cargo.lock | grep -qE '^version = "1[.]1[.](([0-5])([-+][^"]*)?|6-[^"]*)"$'; then
  echo "ERROR: rustix below its security floor 1.1.6 is in Cargo.lock (RUSTSEC-2026-0486)" >&2
  exit 1
fi
if grep -A1 '^name = "libz-sys"$' Cargo.lock | grep -qE '^version = "1[.]1[.](([0-9]|[1-2][0-9]|3[0-2])([-+][^"]*)?|33-[^"]*)"$'; then
  echo "ERROR: libz-sys below its security floor 1.1.33 is in Cargo.lock (RUSTSEC-2026-0544)" >&2
  exit 1
fi
# <<< pkgmgr lock-patch

cargo build --locked --release

mkdir -p $OUTPUT_DIR/usr/bin
install -m 755 target/release/eza $OUTPUT_DIR/usr/bin/eza
