#!/bin/sh
# Imported from Wolfi `xh` (0.26.1, rust) by pkgmgr import-wolfi.
set -eu
export CC=gcc
export LD=gcc
# Reproducibility (per minimal-repro's guide): strip absolute build
# paths (source dir + cargo registry) and disable incremental builds.
export RUSTFLAGS="-C linker=gcc --remap-path-prefix=$(pwd)=/builddir --remap-path-prefix=$HOME/.cargo=/cargo"
export CARGO_INCREMENTAL=0
# >>> pkgmgr lock-patch (generated; regenerate with `pkgmgr lock-patch xh`, never edit)
# security-floors-lock.patch is a cargo-resolved delta against upstream's Cargo.lock; it is
# only valid for the exact lock it was generated from.
echo "205fc8b26d1431adca062d602295ef9ca5032777c703fff2481a0a14305cedd8  Cargo.lock" | sha256sum -c --status - || {
  echo "ERROR: upstream Cargo.lock changed; run: pkgmgr lock-patch xh" >&2
  exit 1
}
patch -Np1 -i ./security-floors-lock.patch
# Security floors (version-agnostic): no locked version below a fixed release.
if grep -A1 '^name = "cookie"$' Cargo.lock | grep -qE '^version = "0[.]18[.](([0-2])([-+][^"]*)?|3-[^"]*)"$'; then
  echo "ERROR: cookie below its security floor 0.18.3 is in Cargo.lock (RUSTSEC-2026-0594)" >&2
  exit 1
fi
if grep -A1 '^name = "crypto-bigint"$' Cargo.lock | grep -qE '^version = "0[.]7[.](([0-5])([-+][^"]*)?|6-[^"]*)"$'; then
  echo "ERROR: crypto-bigint below its security floor 0.7.6 is in Cargo.lock (RUSTSEC-2026-0387)" >&2
  exit 1
fi
if grep -A1 '^name = "ctutils"$' Cargo.lock | grep -qE '^version = "0[.]4[.](([0-3])([-+][^"]*)?|4-[^"]*)"$'; then
  echo "ERROR: ctutils below its security floor 0.4.4 is in Cargo.lock (RUSTSEC-2026-0385)" >&2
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
if grep -A1 '^name = "time"$' Cargo.lock | grep -qE '^version = "0[.]3[.](([0-9]|[1-3][0-9]|4[0-6])([-+][^"]*)?|47-[^"]*)"$'; then
  echo "ERROR: time below its security floor 0.3.47 is in Cargo.lock (RUSTSEC-2026-0009)" >&2
  exit 1
fi
if grep -A1 '^name = "tokio"$' Cargo.lock | grep -qE '^version = "1[.]54[.]((0)([-+][^"]*)?|1-[^"]*)"$'; then
  echo "ERROR: tokio below its security floor 1.54.1 is in Cargo.lock (RUSTSEC-2026-0384)" >&2
  exit 1
fi
if grep -A1 '^name = "url"$' Cargo.lock | grep -qE '^version = "2[.]5[.](([0-8])([-+][^"]*)?|9-[^"]*)"$'; then
  echo "ERROR: url below its security floor 2.5.9 is in Cargo.lock (RUSTSEC-2026-0592)" >&2
  exit 1
fi
# <<< pkgmgr lock-patch

# CVE-2026-111943 regression guard, fail-closed. Upstream's Cargo.lock has carried
# the fixed crates since 0.26.3 (rustls-webpki 0.103.16 distrusts the 8 eMudhra
# intermediates; webpki-root-certs 1.0.10 drops emSign ECC Root CA - G3), so the
# carried lock patch is gone. Keep proving it on every bump: the verifier must be
# present, and no pre-fix rustls-webpki 0.103.x or webpki-roots / webpki-root-certs
# 1.0.x may come back.
grep -q '^name = "rustls-webpki"$' Cargo.lock || {
  echo "ERROR: rustls-webpki is not in Cargo.lock; re-check the CVE-2026-111943 guard" >&2
  exit 1
}
if grep -A1 -E '^name = "(rustls-webpki|webpki-roots|webpki-root-certs)"$' Cargo.lock |
  grep -qE '^version = "(0[.]103[.]([0-9]|1[0-5])|1[.]0[.][0-9])"$'; then
  echo "ERROR: a pre-CVE-2026-111943 rustls-webpki / webpki-roots is in Cargo.lock" >&2
  exit 1
fi

cargo build --locked --release
mkdir -p "$OUTPUT_DIR/usr/bin"
cp "target/release/xh" "$OUTPUT_DIR/usr/bin/"
ln -s xh "$OUTPUT_DIR/usr/bin/xhs"
