#!/usr/bin/env bash
set -euo pipefail

export CC=gcc
export LD=gcc
export RUSTFLAGS="-C linker=gcc --remap-path-prefix=$(pwd)=/builddir --remap-path-prefix=$HOME/.cargo=/cargo"

# >>> pkgmgr lock-patch (generated; regenerate with `pkgmgr lock-patch lsd`, never edit)
# not floored (dev_only): crossbeam-epoch 0.9.18 RUSTSEC-2026-0204
# security-floors-lock.patch is a cargo-resolved delta against upstream's Cargo.lock; it is
# only valid for the exact lock it was generated from.
echo "3a9b98aef9de852107b6ebfce7a564824f59201825a0d98720ce37b3999c66b2  Cargo.lock" | sha256sum -c --status - || {
  echo "ERROR: upstream Cargo.lock changed; run: pkgmgr lock-patch lsd" >&2
  exit 1
}
patch -Np1 -i ./security-floors-lock.patch
# Security floors (version-agnostic): no locked version below a fixed release.
if grep -A1 '^name = "libz-sys"$' Cargo.lock | grep -qE '^version = "1[.]1[.](([0-9]|[1-2][0-9]|30)([-+][^"]*)?|31-[^"]*)"$'; then
  echo "ERROR: libz-sys below its security floor 1.1.31 is in Cargo.lock (RUSTSEC-2026-0418)" >&2
  exit 1
fi
if grep -A1 '^name = "rustix"$' Cargo.lock | grep -qE '^version = "(1[.]1[.](([0-5])([-+][^"]*)?|6-[^"]*)|1[.]0[.][0-9]+([-+][^"]*)?)"$'; then
  echo "ERROR: rustix below its security floor 1.1.6 is in Cargo.lock (RUSTSEC-2026-0486)" >&2
  exit 1
fi
if grep -A1 '^name = "url"$' Cargo.lock | grep -qE '^version = "2[.]5[.](([0-8])([-+][^"]*)?|9-[^"]*)"$'; then
  echo "ERROR: url below its security floor 2.5.9 is in Cargo.lock (RUSTSEC-2026-0592)" >&2
  exit 1
fi
if grep -A1 '^name = "libz-sys"$' Cargo.lock | grep -qE '^version = "1[.]1[.](([0-9]|[1-2][0-9]|3[0-2])([-+][^"]*)?|33-[^"]*)"$'; then
  echo "ERROR: libz-sys below its security floor 1.1.33 is in Cargo.lock (RUSTSEC-2026-0544)" >&2
  exit 1
fi
# <<< pkgmgr lock-patch

cargo build --locked --release

install -D -m 0755 target/release/lsd "$OUTPUT_DIR/usr/bin/lsd"
