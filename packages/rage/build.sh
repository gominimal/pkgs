#!/bin/sh
set -ex
export CC=gcc
export LD=gcc
export RUSTFLAGS="-C linker=gcc --remap-path-prefix=$(pwd)=/builddir --remap-path-prefix=$HOME/.cargo=/cargo"

# >>> pkgmgr lock-patch (generated; regenerate with `pkgmgr lock-patch rage`, never edit)
# not floored (dev_only): quick-xml 0.26.0 RUSTSEC-2026-0194
# not floored (dev_only): quick-xml 0.26.0 RUSTSEC-2026-0195
# not floored (dev_only): serde_json 1.0.154 RUSTSEC-2026-0649
# not floored (dev_only): serde_json 1.0.154 RUSTSEC-2026-0650
# not floored (dev_only): serde_json 1.0.154 RUSTSEC-2026-0659
# security-floors-lock.patch is a cargo-resolved delta against upstream's Cargo.lock; it is
# only valid for the exact lock it was generated from.
echo "2d5425575e72f6aa2dea7bb30770ffb5ab791837fed60f419fb94f7880570a20  Cargo.lock" | sha256sum -c --status - || {
  echo "ERROR: upstream Cargo.lock changed; run: pkgmgr lock-patch rage" >&2
  exit 1
}
patch -Np1 -i ./security-floors-lock.patch
# Security floors (version-agnostic): no locked version below a fixed release.
if grep -A1 '^name = "curve25519-dalek"$' Cargo.lock | grep -qE '^version = "(5[.]1[.]0-[^"]*|5[.]0[.][0-9]+([-+][^"]*)?)"$'; then
  echo "ERROR: curve25519-dalek below its security floor 5.1.0 is in Cargo.lock (RUSTSEC-2026-0620)" >&2
  exit 1
fi
if grep -A1 '^name = "p521"$' Cargo.lock | grep -qE '^version = "0[.]14[.]((0)([-+][^"]*)?|1-[^"]*)"$'; then
  echo "ERROR: p521 below its security floor 0.14.1 is in Cargo.lock (RUSTSEC-2026-0662)" >&2
  exit 1
fi
# <<< pkgmgr lock-patch

# rust-toolchain.toml pins 1.87.0 (the MSRV) for rustup users; we have no
# rustup, so cargo uses our rust. rage-mount (the mount feature) needs FUSE
# and isn't built.
cargo build --release --locked -p rage --bin rage --bin rage-keygen

mkdir -p $OUTPUT_DIR/usr/bin
install -m 755 target/release/rage $OUTPUT_DIR/usr/bin/rage
install -m 755 target/release/rage-keygen $OUTPUT_DIR/usr/bin/rage-keygen
