#!/bin/sh
set -ex
export CC=gcc
export LD=gcc
export RUSTFLAGS="-C linker=gcc"

# >>> pkgmgr lock-patch (generated; regenerate with `pkgmgr lock-patch weathr`, never edit)
# not floored (unreachable): anyhow 1.0.101 RUSTSEC-2026-0190
# security-floors-lock.patch is a cargo-resolved delta against upstream's Cargo.lock; it is
# only valid for the exact lock it was generated from.
echo "e1e7c0035148a0682c753a278bd778ead936c6791c80a04d6dc52392ca0c332a  Cargo.lock" | sha256sum -c --status - || {
  echo "ERROR: upstream Cargo.lock changed; run: pkgmgr lock-patch weathr" >&2
  exit 1
}
patch -Np1 -i ./security-floors-lock.patch
# Security floors (version-agnostic): no locked version below a fixed release.
if grep -A1 '^name = "h2"$' Cargo.lock | grep -qE '^version = "0[.]4[.](([0-9]|1[0-5])([-+][^"]*)?|16-[^"]*)"$'; then
  echo "ERROR: h2 below its security floor 0.4.16 is in Cargo.lock (RUSTSEC-2026-0258)" >&2
  exit 1
fi
if grep -A1 '^name = "quinn-proto"$' Cargo.lock | grep -qE '^version = "0[.]11[.](([0-9]|1[0-8])([-+][^"]*)?|19-[^"]*)"$'; then
  echo "ERROR: quinn-proto below its security floor 0.11.19 is in Cargo.lock (RUSTSEC-2026-0037, RUSTSEC-2026-0185, RUSTSEC-2026-0338, RUSTSEC-2026-0339, RUSTSEC-2026-0340, RUSTSEC-2026-0342, RUSTSEC-2026-0523, RUSTSEC-2026-0524)" >&2
  exit 1
fi
if grep -A1 '^name = "quinn-udp"$' Cargo.lock | grep -qE '^version = "0[.]5[.](([0-9]|1[0-5])([-+][^"]*)?|16-[^"]*)"$'; then
  echo "ERROR: quinn-udp below its security floor 0.5.16 is in Cargo.lock (RUSTSEC-2026-0538)" >&2
  exit 1
fi
if grep -A1 '^name = "rand"$' Cargo.lock | grep -qE '^version = "0[.]10[.]((0)([-+][^"]*)?|1-[^"]*)"$'; then
  echo "ERROR: rand below its security floor 0.10.1 is in Cargo.lock (RUSTSEC-2026-0097)" >&2
  exit 1
fi
if grep -A1 '^name = "rand"$' Cargo.lock | grep -qE '^version = "0[.]9[.](([0-2])([-+][^"]*)?|3-[^"]*)"$'; then
  echo "ERROR: rand below its security floor 0.9.3 is in Cargo.lock (RUSTSEC-2026-0097)" >&2
  exit 1
fi
if grep -A1 '^name = "rustix"$' Cargo.lock | grep -qE '^version = "1[.]1[.](([0-5])([-+][^"]*)?|6-[^"]*)"$'; then
  echo "ERROR: rustix below its security floor 1.1.6 is in Cargo.lock (RUSTSEC-2026-0486)" >&2
  exit 1
fi
if grep -A1 '^name = "rustls"$' Cargo.lock | grep -qE '^version = "0[.]23[.](([0-9]|[1-3][0-9]|4[0-5])([-+][^"]*)?|46-[^"]*)"$'; then
  echo "ERROR: rustls below its security floor 0.23.46 is in Cargo.lock (RUSTSEC-2026-0285, RUSTSEC-2026-0346, RUSTSEC-2026-0348, RUSTSEC-2026-0349)" >&2
  exit 1
fi
if grep -A1 '^name = "rustls-webpki"$' Cargo.lock | grep -qE '^version = "0[.]103[.](([0-9]|1[0-5])([-+][^"]*)?|16-[^"]*)"$'; then
  echo "ERROR: rustls-webpki below its security floor 0.103.16 is in Cargo.lock (RUSTSEC-2026-0049, RUSTSEC-2026-0098, RUSTSEC-2026-0099, RUSTSEC-2026-0104, RUSTSEC-2026-0382)" >&2
  exit 1
fi
if grep -A1 '^name = "serde_json"$' Cargo.lock | grep -qE '^version = "1[.]0[.](([0-9]|[1-9][0-9]|1[0-4][0-9]|15[0-6])([-+][^"]*)?|157-[^"]*)"$'; then
  echo "ERROR: serde_json below its security floor 1.0.157 is in Cargo.lock (RUSTSEC-2026-0649, RUSTSEC-2026-0650, RUSTSEC-2026-0659)" >&2
  exit 1
fi
if grep -A1 '^name = "tokio"$' Cargo.lock | grep -qE '^version = "(1[.]51[.](([0-5])([-+][^"]*)?|6-[^"]*)|1[.]49[.][0-9]+([-+][^"]*)?)"$'; then
  echo "ERROR: tokio below its security floor 1.51.6 is in Cargo.lock (RUSTSEC-2026-0386)" >&2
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
# <<< pkgmgr lock-patch

# Security floor: Cargo.lock must hold no version below the fix in its series.
#   rustls-webpki 0.103.x: >= 0.103.16 (CVE-2026-111943, RUSTSEC-2026-0382)
#   webpki-roots 1.0.x: >= 1.0.10 (CVE-2026-111943, RUSTSEC-2026-0383)
#   webpki-root-certs 1.0.x: >= 1.0.10 (CVE-2026-111943, RUSTSEC-2026-0383)
if grep -A1 -E '^name = "(rustls-webpki|webpki-roots|webpki-root-certs)"$' Cargo.lock |
  grep -qE '^version = "(0[.]103[.]([0-9]|1[0-5])|1[.]0[.][0-9])"$'; then
  echo "ERROR: a pre-CVE-2026-111943 rustls-webpki / webpki-roots is still in Cargo.lock" >&2
  exit 1
fi

cargo build --locked --release

install -D -m 0755 target/release/weathr "$OUTPUT_DIR/usr/bin/weathr"
