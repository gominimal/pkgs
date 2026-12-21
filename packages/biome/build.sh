#!/bin/sh
set -ex

export CC=gcc
export LD=gcc
# biome_cli's Cargo version is "0.0.0"; upstream stamps the real one via this
# env var at compile time (`option_env!("BIOME_VERSION")` in crates/biome_cli
# and crates/biome_configuration). Without it the binary reports 0.0.0 and
# warns on every config `$schema`. See gominimal/pkgs#637.
export BIOME_VERSION="$MINIMAL_ARG_VERSION"
# Upstream's .cargo/config.toml sets `[profile.release] lto = true` (fat LTO), which
# runs the whole crate graph's final optimisation on one core. Thin LTO keeps
# cross-crate inlining and runs in parallel; it is reproducible because of the
# detbuild entropy shim on the build below (same recipe as codex, pkgs#1713).
# v0 mangling: the legacy scheme's per-instance hashes are the other source of
# symbol-order churn (the nushell / difftastic fix, gominimal/inbox#253).
export CARGO_PROFILE_RELEASE_LTO=thin
export RUSTFLAGS="-C linker=gcc -C symbol-mangling-version=v0 --remap-path-prefix=$(pwd)=/builddir --remap-path-prefix=$HOME/.cargo=/cargo"

# >>> pkgmgr lock-patch (generated; regenerate with `pkgmgr lock-patch biome`, never edit)
# security-floors-lock.patch is a cargo-resolved delta against upstream's Cargo.lock; it is
# only valid for the exact lock it was generated from.
echo "5ca14e2b527b40467212dabd2ae1d7099548c3bd4bb3bbd81fd6aacd4bb63d87  Cargo.lock" | sha256sum -c --status - || {
  echo "ERROR: upstream Cargo.lock changed; run: pkgmgr lock-patch biome" >&2
  exit 1
}
patch -Np1 -i ./security-floors-lock.patch
# Security floors (version-agnostic): no locked version below a fixed release.
if grep -A1 '^name = "cookie"$' Cargo.lock | grep -qE '^version = "0[.]18[.](([0-2])([-+][^"]*)?|3-[^"]*)"$'; then
  echo "ERROR: cookie below its security floor 0.18.3 is in Cargo.lock (RUSTSEC-2026-0594)" >&2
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

# All network access happens here, with real entropy: crates are fetched (and
# checked against Cargo.lock) before the shim below is loaded, so no TLS session
# runs with the shim's fixed bytes. No build script biome_cli reaches downloads
# anything (checked for 2.6.9), so the build below needs no network.
cargo fetch --locked

# Deterministic build-time entropy (packages/detbuild): interposes getrandom /
# getentropy so build.rs / proc-macro / rustc-internal HashMaps iterate in the same
# order every build. It wraps only the offline BUILD (`--frozen` refuses any network
# access); the produced binary is unaffected.
LD_PRELOAD=/usr/lib/minimal/libdetbuild.so cargo build --frozen --release -p biome_cli

# For comparing two builds of the same spec (the reproducibility check).
echo "biome binary: $(sha256sum target/release/biome | cut -d' ' -f1) $(stat -c %s target/release/biome) bytes"

mkdir -p $OUTPUT_DIR/usr/bin
cp target/release/biome $OUTPUT_DIR/usr/bin/
