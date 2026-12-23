#!/bin/sh
set -ex
export CC=gcc
export LD=gcc
export RUSTFLAGS="-C linker=gcc"

# >>> pkgmgr lock-patch (generated; regenerate with `pkgmgr lock-patch railway`, never edit)
# not floored (unreachable): pageant 0.2.0 GHSA-662x-8wvj-2276
# not floored (unreachable): pageant 0.2.0 GHSA-g4mp-vgx3-xrvm
# security-floors-lock.patch is a cargo-resolved delta against upstream's Cargo.lock; it is
# only valid for the exact lock it was generated from.
echo "d423e5e5908d4a033f3f2cb2df81b2fe921a4b39caa212bd6fc84176c9c44669  Cargo.lock" | sha256sum -c --status - || {
  echo "ERROR: upstream Cargo.lock changed; run: pkgmgr lock-patch railway" >&2
  exit 1
}
patch -Np1 -i ./security-floors-lock.patch
# Security floors (version-agnostic): no locked version below a fixed release.
if grep -A1 '^name = "serde_with"$' Cargo.lock | grep -qE '^version = "(3[.]21[.]0-[^"]*|3[.](17|18|19|20)[.][0-9]+([-+][^"]*)?)"$'; then
  echo "ERROR: serde_with below its security floor 3.21.0 is in Cargo.lock (GHSA-7gcf-g7xr-8hxj)" >&2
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

install -D -m 0755 target/release/railway "$OUTPUT_DIR/usr/bin/railway"
