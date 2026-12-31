#!/bin/sh
set -ex

# The sandbox has no `cc` symlink, so force gcc for both cargo's cc-rs builds
# and the init blob compiled by init_blob/build.rs.
export CC=gcc
export LD=gcc
export RUSTFLAGS="-C linker=gcc --remap-path-prefix=$(pwd)=/builddir --remap-path-prefix=$HOME/.cargo=/cargo"

# >>> pkgmgr lock-patch (generated; regenerate with `pkgmgr lock-patch libkrun`, never edit)
# not floored (unreachable): lru 0.16.3 RUSTSEC-2026-0253
# security-floors-lock.patch is a cargo-resolved delta against upstream's Cargo.lock; it is
# only valid for the exact lock it was generated from.
echo "2981e08fc59570cdea83f27e43b6799c56d8fbd27614f61e842334ce84b31a88  Cargo.lock" | sha256sum -c --status - || {
  echo "ERROR: upstream Cargo.lock changed; run: pkgmgr lock-patch libkrun" >&2
  exit 1
}
patch -Np1 -i ./security-floors-lock.patch
# Security floors (version-agnostic): no locked version below a fixed release.
if grep -A1 '^name = "anyhow"$' Cargo.lock | grep -qE '^version = "1[.]0[.](([0-9]|[1-9][0-9]|10[0-2])([-+][^"]*)?|103-[^"]*)"$'; then
  echo "ERROR: anyhow below its security floor 1.0.103 is in Cargo.lock (RUSTSEC-2026-0190)" >&2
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
if grep -A1 '^name = "serde_json"$' Cargo.lock | grep -qE '^version = "1[.]0[.](([0-9]|[1-9][0-9]|1[0-4][0-9]|15[0-6])([-+][^"]*)?|157-[^"]*)"$'; then
  echo "ERROR: serde_json below its security floor 1.0.157 is in Cargo.lock (RUSTSEC-2026-0649, RUSTSEC-2026-0650, RUSTSEC-2026-0659)" >&2
  exit 1
fi
if grep -A1 '^name = "tar"$' Cargo.lock | grep -qE '^version = "0[.]4[.](([0-9]|[1-3][0-9]|4[0-5])([-+][^"]*)?|46-[^"]*)"$'; then
  echo "ERROR: tar below its security floor 0.4.46 is in Cargo.lock (GHSA-3pv8-6f4r-ffg2)" >&2
  exit 1
fi
if grep -A1 '^name = "tokio"$' Cargo.lock | grep -qE '^version = "(1[.]51[.](([0-5])([-+][^"]*)?|6-[^"]*)|1[.]50[.][0-9]+([-+][^"]*)?)"$'; then
  echo "ERROR: tokio below its security floor 1.51.6 is in Cargo.lock (RUSTSEC-2026-0386)" >&2
  exit 1
fi
if grep -A1 '^name = "zstd"$' Cargo.lock | grep -qE '^version = "0[.]13[.](([0-3])([-+][^"]*)?|4-[^"]*)"$'; then
  echo "ERROR: zstd below its security floor 0.13.4 is in Cargo.lock (RUSTSEC-2026-0391)" >&2
  exit 1
fi
if grep -A1 '^name = "zstd-safe"$' Cargo.lock | grep -qE '^version = "(7[.]4[.]0-[^"]*|7[.]2[.][0-9]+([-+][^"]*)?)"$'; then
  echo "ERROR: zstd-safe below its security floor 7.4.0 is in Cargo.lock (RUSTSEC-2026-0395, RUSTSEC-2026-0396, RUSTSEC-2026-0397, RUSTSEC-2026-0398, RUSTSEC-2026-0399, RUSTSEC-2026-0400, RUSTSEC-2026-0401, RUSTSEC-2026-0402, RUSTSEC-2026-0403, RUSTSEC-2026-0404, RUSTSEC-2026-0405, RUSTSEC-2026-0406)" >&2
  exit 1
fi
if grep -A1 '^name = "zstd-sys"$' Cargo.lock | grep -qE '^version = "2[.]1[.](([0-1])([-+][^"]*)?|2-[^"]*)"$'; then
  echo "ERROR: zstd-sys below its security floor 2.1.2 is in Cargo.lock (RUSTSEC-2026-0410)" >&2
  exit 1
fi
# <<< pkgmgr lock-patch

# vsock fixes (see build.ncl). Applied by explicit name, not by glob. `set -e`
# plus patch's non-zero exit on a rejected hunk makes a stale patch abort the
# build; a silently-skipped patch would publish a libkrun that looks fixed and
# is not. -F0: patch's default fuzz 2 lets a hunk whose context went stale
# apply somewhere else and still succeed (0001's update_peer_credit hunk did
# against 1.19.7, gominimal/pkgs#1018), so a stale hunk must fail instead.
patch -F0 -Np1 -i "0001-vsock-bound-outstanding-packets.patch"
patch -F0 -Np1 -i "0002-vsock-refuse-stream-when-unix-proxy-creation-fails.patch"

# BLK=1 enables virtio-blk (exports krun_add_disk2); `blk` is not a default
# libkrun feature, so consumers fail to link without it.
make CC=gcc BLK=1 -j"$(nproc)"
# Install to lib (not the Makefile's default lib64), matching the repo convention.
make CC=gcc BLK=1 install PREFIX=/usr DESTDIR="$OUTPUT_DIR" LIBDIR_Linux=lib
