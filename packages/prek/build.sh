#!/bin/sh
set -ex
export CC=gcc
export LD=gcc
export RUSTFLAGS="-C linker=gcc"

# >>> pkgmgr lock-patch (generated; regenerate with `pkgmgr lock-patch prek`, never edit)
# security-floors-lock.patch is a cargo-resolved delta against upstream's Cargo.lock; it is
# only valid for the exact lock it was generated from.
echo "0ede3a0c9643e0530bf50df20f392a5521bea1b8a8ce1bd01de1a173ce218928  Cargo.lock" | sha256sum -c --status - || {
  echo "ERROR: upstream Cargo.lock changed; run: pkgmgr lock-patch prek" >&2
  exit 1
}
patch -Np1 -i ./security-floors-lock.patch
# Security floors (version-agnostic): no locked version below a fixed release.
if grep -A1 '^name = "crossbeam-epoch"$' Cargo.lock | grep -qE '^version = "0[.]9[.](([0-9]|1[0-9])([-+][^"]*)?|20-[^"]*)"$'; then
  echo "ERROR: crossbeam-epoch below its security floor 0.9.20 is in Cargo.lock (RUSTSEC-2026-0204)" >&2
  exit 1
fi
if grep -A1 '^name = "memmap2"$' Cargo.lock | grep -qE '^version = "0[.]9[.](([0-9]|10)([-+][^"]*)?|11-[^"]*)"$'; then
  echo "ERROR: memmap2 below its security floor 0.9.11 is in Cargo.lock (RUSTSEC-2026-0186)" >&2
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
# <<< pkgmgr lock-patch

# Security floor (data/security_floors.toml): kept by pkgmgr when the lock
# patch it guarded became unnecessary. No pre-fix version may be locked.
if grep -A1 -E '^name = "(rustls-webpki|webpki-roots|webpki-root-certs)"$' Cargo.lock |
  grep -qE '^version = "(0[.]103[.]([0-9]|1[0-5])|1[.]0[.][0-9])"$'; then
  echo "ERROR: a pre-CVE-2026-111943 rustls-webpki / webpki-roots is still in Cargo.lock" >&2
  exit 1
fi

# Trust the system CA store (/etc/ssl/certs) by default instead of the
# webpki-root-certs list compiled into prek, so a fix to ca-certificates
# reaches prek's toolchain downloads without a rebuild (CVE-2026-111943,
# eMudhra). Upstream only does this when PREK_SYSTEM_CERTS=1 (PREK_NATIVE_TLS
# before 0.6.0, still a deprecated alias); patch the unset
# case to "on when the system bundle exists", since native TLS with no
# ca-certificates installed would trust nothing. An explicit PREK_SYSTEM_CERTS
# or PREK_NATIVE_TLS (0 or 1) still wins. The grep makes an upstream rewrite of this code fail
# the build instead of silently dropping the default.
sed -i 's|^        \.unwrap_or(false);$|        .unwrap_or_else(\|\| std::path::Path::new("/etc/ssl/certs/ca-certificates.crt").is_file()); // minimal: system CA store by default|' crates/prek/src/http.rs
grep -q 'minimal: system CA store by default' crates/prek/src/http.rs || { echo "ERROR: prek system-certs default patch did not apply; crates/prek/src/http.rs changed upstream" >&2; exit 1; }

cargo build --locked --release

mkdir -p $OUTPUT_DIR/usr/bin
ls -lah target/release
cp target/release/prek $OUTPUT_DIR/usr/bin
