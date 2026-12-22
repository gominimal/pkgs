#!/bin/sh
set -ex
export CC=gcc
export LD=gcc
export RUSTFLAGS="-C linker=gcc --remap-path-prefix=$(pwd)=/builddir --remap-path-prefix=$HOME/.cargo=/cargo"

# >>> pkgmgr lock-patch (generated; regenerate with `pkgmgr lock-patch zizmor`, never edit)
# security-floors-lock.patch is a cargo-resolved delta against upstream's Cargo.lock; it is
# only valid for the exact lock it was generated from.
echo "df2f79729e18d3a90b8f03c0979402be31fede2718daa6f2c18ada1955302df2  Cargo.lock" | sha256sum -c --status - || {
  echo "ERROR: upstream Cargo.lock changed; run: pkgmgr lock-patch zizmor" >&2
  exit 1
}
patch -Np1 -i ./security-floors-lock.patch
# Security floors (version-agnostic): no locked version below a fixed release.
if grep -A1 '^name = "crossbeam-epoch"$' Cargo.lock | grep -qE '^version = "0[.]9[.](([0-9]|1[0-9])([-+][^"]*)?|20-[^"]*)"$'; then
  echo "ERROR: crossbeam-epoch below its security floor 0.9.20 is in Cargo.lock (RUSTSEC-2026-0204)" >&2
  exit 1
fi
if grep -A1 '^name = "h2"$' Cargo.lock | grep -qE '^version = "0[.]4[.](([0-9]|1[0-5])([-+][^"]*)?|16-[^"]*)"$'; then
  echo "ERROR: h2 below its security floor 0.4.16 is in Cargo.lock (RUSTSEC-2026-0258)" >&2
  exit 1
fi
if grep -A1 '^name = "quinn-proto"$' Cargo.lock | grep -qE '^version = "0[.]11[.](([0-9]|1[0-8])([-+][^"]*)?|19-[^"]*)"$'; then
  echo "ERROR: quinn-proto below its security floor 0.11.19 is in Cargo.lock (RUSTSEC-2026-0338, RUSTSEC-2026-0339, RUSTSEC-2026-0340, RUSTSEC-2026-0341, RUSTSEC-2026-0342, RUSTSEC-2026-0523, RUSTSEC-2026-0524)" >&2
  exit 1
fi
if grep -A1 '^name = "quinn-udp"$' Cargo.lock | grep -qE '^version = "0[.]5[.](([0-9]|1[0-5])([-+][^"]*)?|16-[^"]*)"$'; then
  echo "ERROR: quinn-udp below its security floor 0.5.16 is in Cargo.lock (RUSTSEC-2026-0538)" >&2
  exit 1
fi
if grep -A1 '^name = "rustix"$' Cargo.lock | grep -qE '^version = "1[.]1[.](([0-5])([-+][^"]*)?|6-[^"]*)"$'; then
  echo "ERROR: rustix below its security floor 1.1.6 is in Cargo.lock (RUSTSEC-2026-0486)" >&2
  exit 1
fi
if grep -A1 '^name = "serde_json"$' Cargo.lock | grep -qE '^version = "1[.]0[.](([0-9]|[1-9][0-9]|1[0-4][0-9]|15[0-6])([-+][^"]*)?|157-[^"]*)"$'; then
  echo "ERROR: serde_json below its security floor 1.0.157 is in Cargo.lock (RUSTSEC-2026-0649, RUSTSEC-2026-0650, RUSTSEC-2026-0659)" >&2
  exit 1
fi
if grep -A1 '^name = "url"$' Cargo.lock | grep -qE '^version = "2[.]5[.](([0-8])([-+][^"]*)?|9-[^"]*)"$'; then
  echo "ERROR: url below its security floor 2.5.9 is in Cargo.lock (RUSTSEC-2026-0592)" >&2
  exit 1
fi
# <<< pkgmgr lock-patch

# Security floor (data/security_floors.toml): kept by pkgmgr when the lock
# patch it guarded became unnecessary. No pre-fix version may be locked.
if grep -A1 -E '^name = "(rustls-webpki|webpki-roots|webpki-root-certs)"$' Cargo.lock |
  grep -qE '^version = "(0[.]103[.]([0-9]|1[0-5])|1[.]0[.][0-9])"$'; then
  echo "ERROR: a pre-CVE-2026-111943 rustls-webpki / webpki-roots is still in Cargo.lock" >&2
  exit 1
fi

cargo build --locked --release --package zizmor

install -D -m 0755 target/release/zizmor "$OUTPUT_DIR/usr/bin/zizmor"
