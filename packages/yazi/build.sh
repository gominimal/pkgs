#!/bin/sh
set -ex
export CARGO_INCREMENTAL=0
export CC=gcc
export LD=gcc
export RUSTFLAGS="-C linker=gcc"

# yazi 26.8+ embeds a build-time git SHA: yazi-version/build.rs runs vergen,
# which needs a `.git` dir + `git` binary. Our hermetic build is a tarball
# extract with neither, so vergen warns "Unable to set VERGEN_GIT_SHA" and emits
# nothing — then `env!("VERGEN_GIT_SHA")` in yazi-version/src/lib.rs is a
# compile-time hard error. Provide it in the environment (env! reads the ambient
# process env when the build script sets nothing). Fixed, not the real commit,
# so two builds stay byte-identical; `yazi --version` reports the release.
export VERGEN_GIT_SHA="v${MINIMAL_ARG_VERSION}"

# >>> pkgmgr lock-patch (generated; regenerate with `pkgmgr lock-patch yazi`, never edit)
# not floored (unreachable): pageant 0.2.2 GHSA-662x-8wvj-2276
# not floored (unreachable): pageant 0.2.2 GHSA-g4mp-vgx3-xrvm
# security-floors-lock.patch is a cargo-resolved delta against upstream's Cargo.lock; it is
# only valid for the exact lock it was generated from.
echo "d0b740be4916d9ec6a1d54532e31370dfd5342cf8ed41478c7bf1532ba2162e2  Cargo.lock" | sha256sum -c --status - || {
  echo "ERROR: upstream Cargo.lock changed; run: pkgmgr lock-patch yazi" >&2
  exit 1
}
patch -Np1 -i ./security-floors-lock.patch
# Security floors (version-agnostic): no locked version below a fixed release.
if grep -A1 '^name = "crypto-bigint"$' Cargo.lock | grep -qE '^version = "0[.]7[.](([0-5])([-+][^"]*)?|6-[^"]*)"$'; then
  echo "ERROR: crypto-bigint below its security floor 0.7.6 is in Cargo.lock (RUSTSEC-2026-0387)" >&2
  exit 1
fi
if grep -A1 '^name = "ctutils"$' Cargo.lock | grep -qE '^version = "0[.]4[.](([0-3])([-+][^"]*)?|4-[^"]*)"$'; then
  echo "ERROR: ctutils below its security floor 0.4.4 is in Cargo.lock (RUSTSEC-2026-0385)" >&2
  exit 1
fi
if grep -A1 '^name = "curve25519-dalek"$' Cargo.lock | grep -qE '^version = "(5[.]1[.]0-[^"]*|5[.]0[.][0-9]+([-+][^"]*)?)"$'; then
  echo "ERROR: curve25519-dalek below its security floor 5.1.0 is in Cargo.lock (RUSTSEC-2026-0620)" >&2
  exit 1
fi
if grep -A1 '^name = "p521"$' Cargo.lock | grep -qE '^version = "0[.]14[.]((0)([-+][^"]*)?|1-[^"]*)"$'; then
  echo "ERROR: p521 below its security floor 0.14.1 is in Cargo.lock (RUSTSEC-2026-0662)" >&2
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

cargo build --release --locked

mkdir -p $OUTPUT_DIR/usr/bin
cp target/release/yazi $OUTPUT_DIR/usr/bin
# ya (yazi-cli) is a default workspace member: the plugin/flavor manager and
# DDS client the docs tell users to run.
cp target/release/ya $OUTPUT_DIR/usr/bin
