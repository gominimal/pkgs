#!/bin/sh
# Imported from Wolfi `ruff` (0.17.8, rust) by pkgmgr import-wolfi.
set -eu
export CC=gcc
export LD=gcc
# Reproducibility (per minimal-repro's guide): strip absolute build
# paths (source dir + cargo registry) and disable incremental builds.
export RUSTFLAGS="-C linker=gcc --remap-path-prefix=$(pwd)=/builddir --remap-path-prefix=$HOME/.cargo=/cargo"
export CARGO_INCREMENTAL=0
# Link pkgs' libzstd instead of the copy vendored in zstd-sys, so a fix to
# pkgs' zstd reaches ruff through the one shared library. ruff reaches zstd through ruff_db / ty_vendored -> zip: the
# vendored typeshed zip is zstd-compressed, because the workspace build turns
# on ty_vendored's `zstd` feature (via ty_project). zstd-sys's build script
# panics when pkg-config cannot find libzstd; the NEEDED check below fails
# closed if a bundled copy is ever linked instead.
export ZSTD_SYS_USE_PKG_CONFIG=1
# zstd 1.6.0 fixes CVE-2026-124851 (uninitialized memory in streaming
# decompression). Refuse to link an older libzstd.
if ! pkg-config --atleast-version=1.6.0 libzstd; then
  echo "ERROR: libzstd $(pkg-config --modversion libzstd) is older than 1.6.0 (CVE-2026-124851)" >&2
  exit 1
fi
# >>> pkgmgr lock-patch (generated; regenerate with `pkgmgr lock-patch ruff`, never edit)
# security-floors-lock.patch is a cargo-resolved delta against upstream's Cargo.lock; it is
# only valid for the exact lock it was generated from.
echo "07977576b1e72dec22af50cd15217b9951213ac7edafdc2e80c443f7c74b5122  Cargo.lock" | sha256sum -c --status - || {
  echo "ERROR: upstream Cargo.lock changed; run: pkgmgr lock-patch ruff" >&2
  exit 1
}
patch -Np1 -i ./security-floors-lock.patch
# Security floors (version-agnostic): no locked version below a fixed release.
if grep -A1 '^name = "crossbeam-epoch"$' Cargo.lock | grep -qE '^version = "0[.]9[.](([0-9]|1[0-9])([-+][^"]*)?|20-[^"]*)"$'; then
  echo "ERROR: crossbeam-epoch below its security floor 0.9.20 is in Cargo.lock (RUSTSEC-2026-0204)" >&2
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

cargo build --locked --release
needed=$(readelf -d target/release/ruff | sed -n 's/.*(NEEDED).*\[\(.*\)\]/\1/p')
if ! printf '%s\n' "$needed" | grep -q '^libzstd[.]so[.]1$'; then
  echo "ERROR: ruff does not link the system libzstd.so.1 (NEEDED: $(echo $needed))" >&2
  exit 1
fi
mkdir -p "$OUTPUT_DIR/usr/bin"
cp "target/release/ruff" "$OUTPUT_DIR/usr/bin/"
