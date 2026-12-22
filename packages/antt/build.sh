#!/bin/sh
# antt: build AnTT's `antt` and `antt-core` from the rattle monorepo's antt/
# folder, and install its standard library.
set -eu

# The Source unpacks the monorepo into the working directory (strip_prefix).
cd antt

export CC=gcc
# Upstream's release profile (fat LTO, one codegen unit, overflow-checks = true)
# is used as written: the README warns that wrapping arithmetic can prove ⊥, and
# antt-core's and antt's build.rs refuse a release build under another
# workspace's profile. antt's build.rs asks the linker for a build id, which its
# proof cache keys on, so nothing here turns build ids off.
export RUSTFLAGS="-C linker=gcc --remap-path-prefix=$(pwd)=/builddir --remap-path-prefix=$HOME/.cargo=/cargo"
export CARGO_INCREMENTAL=0
# >>> pkgmgr lock-patch (generated; regenerate with `pkgmgr lock-patch antt`, never edit)
# security-floors-lock.patch is a cargo-resolved delta against upstream's Cargo.lock; it is
# only valid for the exact lock it was generated from.
echo "c8c347f6a3fadb2ff47ae90d5407c86db8d345a13157a2f02df9d7765ea49447  Cargo.lock" | sha256sum -c --status - || {
  echo "ERROR: upstream Cargo.lock changed; run: pkgmgr lock-patch antt" >&2
  exit 1
}
patch -Np1 -i ../security-floors-lock.patch
# Security floors (version-agnostic): no locked version below a fixed release.
if grep -A1 '^name = "serde_json"$' Cargo.lock | grep -qE '^version = "1[.]0[.](([0-9]|[1-9][0-9]|1[0-4][0-9]|15[0-6])([-+][^"]*)?|157-[^"]*)"$'; then
  echo "ERROR: serde_json below its security floor 1.0.157 is in Cargo.lock (RUSTSEC-2026-0649, RUSTSEC-2026-0650, RUSTSEC-2026-0659)" >&2
  exit 1
fi
# <<< pkgmgr lock-patch

cargo build --release --locked -p antt -p antt-core

mkdir -p "$OUTPUT_DIR/usr/bin"
install -m 755 target/release/antt target/release/antt-core "$OUTPUT_DIR/usr/bin/"

# lib/ links into third_party/ (ported files); copy the files themselves.
mkdir -p "$OUTPUT_DIR/usr/share/antt"
cp -rL lib "$OUTPUT_DIR/usr/share/antt/lib"

doc="$OUTPUT_DIR/usr/share/doc/antt"
mkdir -p "$doc"
cp LICENSE NOTICE.md "$doc/"
for p in lean4 mathlib batteries redtt cubical agda; do
  mkdir -p "$doc/third_party/$p"
  cp third_party/$p/LICENSE* "$doc/third_party/$p/"
  if [ -f third_party/$p/NOTICE ]; then cp third_party/$p/NOTICE "$doc/third_party/$p/"; fi
done
