#!/bin/sh
# Imported from Wolfi `zola` (0.22.1, rust) by pkgmgr import-wolfi.
set -eu
export CC=gcc
export LD=gcc
# Reproducibility (per minimal-repro's guide): strip absolute build paths
# (source dir + cargo registry), disable incremental builds, v0 mangling, and the
# detbuild entropy shim on the build below.
#
# Upstream's release profile is fat LTO with codegen-units = 1, which runs the
# whole graph's optimisation on one core. Thin LTO over 16 units is used instead.
# 0.22.1 showed a function-order permutation with parallel codegen (16.89% of
# bytes differing at equal size); pkgs#525 added cgu=1 together with the entropy
# shim. As with codex (pkgs#1713), the shim is the part that matters: with it,
# parallel codegen at thin LTO builds byte-identically. Don't put `-C codegen-units=1` back in
# RUSTFLAGS for reproducibility; compare two builds' sha256 (echoed below) instead.
#
# symbol-mangling-version=v0 removes the other half: the legacy mangling scheme
# embeds a compilation-session hash in symbol names, which varies run to run.
export CARGO_PROFILE_RELEASE_LTO=thin
export CARGO_PROFILE_RELEASE_CODEGEN_UNITS=16
export RUSTFLAGS="-C linker=gcc --remap-path-prefix=$(pwd)=/builddir --remap-path-prefix=$HOME/.cargo=/cargo -C symbol-mangling-version=v0"
export CARGO_INCREMENTAL=0
# >>> pkgmgr lock-patch (generated; regenerate with `pkgmgr lock-patch zola`, never edit)
# not floored (exception_exists): atty 0.2.14 RUSTSEC-2021-0145
# security-floors-lock.patch is a cargo-resolved delta against upstream's Cargo.lock; it is
# only valid for the exact lock it was generated from.
echo "a4a3410d2179391540a5b42ba863cad61bedeac5c75bf9a45130ece2e37b0694  Cargo.lock" | sha256sum -c --status - || {
  echo "ERROR: upstream Cargo.lock changed; run: pkgmgr lock-patch zola" >&2
  exit 1
}
patch -Np1 -i ./security-floors-lock.patch
# Security floors (version-agnostic): no locked version below a fixed release.
if grep -A1 '^name = "ammonia"$' Cargo.lock | grep -qE '^version = "4[.]1[.](([0-8])([-+][^"]*)?|9-[^"]*)"$'; then
  echo "ERROR: ammonia below its security floor 4.1.9 is in Cargo.lock (RUSTSEC-2021-0157, RUSTSEC-2021-0158, RUSTSEC-2026-0373, RUSTSEC-2026-0533)" >&2
  exit 1
fi
if grep -A1 '^name = "pulldown-cmark"$' Cargo.lock | grep -qE '^version = "0[.]13[.](([0-5])([-+][^"]*)?|6-[^"]*)"$'; then
  echo "ERROR: pulldown-cmark below its security floor 0.13.6 is in Cargo.lock (RUSTSEC-2026-0414, RUSTSEC-2026-0433)" >&2
  exit 1
fi
if grep -A1 '^name = "quinn-proto"$' Cargo.lock | grep -qE '^version = "0[.]11[.](([0-9]|1[0-8])([-+][^"]*)?|19-[^"]*)"$'; then
  echo "ERROR: quinn-proto below its security floor 0.11.19 is in Cargo.lock (RUSTSEC-2026-0338, RUSTSEC-2026-0340, RUSTSEC-2026-0343, RUSTSEC-2026-0523, RUSTSEC-2026-0524)" >&2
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
if grep -A1 '^name = "rustls"$' Cargo.lock | grep -qE '^version = "0[.]23[.](([0-9]|[1-3][0-9]|4[0-5])([-+][^"]*)?|46-[^"]*)"$'; then
  echo "ERROR: rustls below its security floor 0.23.46 is in Cargo.lock (RUSTSEC-2026-0285, RUSTSEC-2026-0346, RUSTSEC-2026-0347, RUSTSEC-2026-0348, RUSTSEC-2026-0349)" >&2
  exit 1
fi
if grep -A1 '^name = "rustls-webpki"$' Cargo.lock | grep -qE '^version = "0[.]103[.](([0-9]|1[0-5])([-+][^"]*)?|16-[^"]*)"$'; then
  echo "ERROR: rustls-webpki below its security floor 0.103.16 is in Cargo.lock (RUSTSEC-2026-0382)" >&2
  exit 1
fi
if grep -A1 '^name = "serde_json"$' Cargo.lock | grep -qE '^version = "1[.]0[.](([0-9]|[1-9][0-9]|1[0-4][0-9]|15[0-6])([-+][^"]*)?|157-[^"]*)"$'; then
  echo "ERROR: serde_json below its security floor 1.0.157 is in Cargo.lock (RUSTSEC-2026-0649, RUSTSEC-2026-0650, RUSTSEC-2026-0659)" >&2
  exit 1
fi
if grep -A1 '^name = "tokio"$' Cargo.lock | grep -qE '^version = "1[.]53[.](([0-2])([-+][^"]*)?|3-[^"]*)"$'; then
  echo "ERROR: tokio below its security floor 1.53.3 is in Cargo.lock (RUSTSEC-2026-0386)" >&2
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
if grep -A1 '^name = "zstd"$' Cargo.lock | grep -qE '^version = "0[.]13[.](([0-3])([-+][^"]*)?|4-[^"]*)"$'; then
  echo "ERROR: zstd below its security floor 0.13.4 is in Cargo.lock (RUSTSEC-2026-0391)" >&2
  exit 1
fi
if grep -A1 '^name = "zstd-safe"$' Cargo.lock | grep -qE '^version = "(7[.]4[.]0-[^"]*|7[.]3[.][0-9]+([-+][^"]*)?)"$'; then
  echo "ERROR: zstd-safe below its security floor 7.4.0 is in Cargo.lock (RUSTSEC-2026-0395, RUSTSEC-2026-0396, RUSTSEC-2026-0397, RUSTSEC-2026-0398, RUSTSEC-2026-0399, RUSTSEC-2026-0400, RUSTSEC-2026-0401, RUSTSEC-2026-0402, RUSTSEC-2026-0403, RUSTSEC-2026-0404, RUSTSEC-2026-0405, RUSTSEC-2026-0406)" >&2
  exit 1
fi
if grep -A1 '^name = "zstd-sys"$' Cargo.lock | grep -qE '^version = "2[.]1[.](([0-1])([-+][^"]*)?|2-[^"]*)"$'; then
  echo "ERROR: zstd-sys below its security floor 2.1.2 is in Cargo.lock (RUSTSEC-2026-0410)" >&2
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
# runs on the shim's fixed bytes. No build script in the dependency graph
# downloads anything (checked for 0.23.6), so the build below needs no network.
cargo fetch --locked

# Deterministic build-time entropy (packages/detbuild, replacing the copy of the
# shim this script used to compile): interposes getrandom/getentropy so build.rs /
# proc-macro / rustc-internal HashMaps iterate identically every build. Runtime
# binary is unaffected. It wraps only the offline BUILD: `--frozen` refuses any
# network access.
LD_PRELOAD=/usr/lib/minimal/libdetbuild.so cargo build --frozen --release

# For comparing two builds of the same spec (the reproducibility check).
echo "zola binary: $(sha256sum target/release/zola | cut -d' ' -f1) $(stat -c %s target/release/zola) bytes"

mkdir -p "$OUTPUT_DIR/usr/bin"
cp "target/release/zola" "$OUTPUT_DIR/usr/bin/"
