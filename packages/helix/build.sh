#!/usr/bin/env bash
set -euo pipefail

export CC=gcc
export LD=gcc
export RUSTFLAGS="-C linker=gcc"
export HELIX_DEFAULT_RUNTIME=/usr/lib/helix/runtime
export HELIX_DISABLE_AUTO_GRAMMAR_BUILD=1

# >>> pkgmgr lock-patch (generated; regenerate with `pkgmgr lock-patch helix`, never edit)
# not floored (dev_only): rand 0.8.5 RUSTSEC-2026-0097
# security-floors-lock.patch is a cargo-resolved delta against upstream's Cargo.lock; it is
# only valid for the exact lock it was generated from.
echo "7af457d8e3dddc98803cd6fe4ba0c85719bcf13ff203a342856c6eb8e40afa60  Cargo.lock" | sha256sum -c --status - || {
  echo "ERROR: upstream Cargo.lock changed; run: pkgmgr lock-patch helix" >&2
  exit 1
}
patch -Np1 -i ./security-floors-lock.patch
# Security floors (version-agnostic): no locked version below a fixed release.
if grep -A1 '^name = "anyhow"$' Cargo.lock | grep -qE '^version = "1[.]0[.](([0-9]|[1-9][0-9]|10[0-2])([-+][^"]*)?|103-[^"]*)"$'; then
  echo "ERROR: anyhow below its security floor 1.0.103 is in Cargo.lock (RUSTSEC-2026-0190)" >&2
  exit 1
fi
if grep -A1 '^name = "bytes"$' Cargo.lock | grep -qE '^version = "(1[.]11[.]((0)([-+][^"]*)?|1-[^"]*)|1[.]7[.][0-9]+([-+][^"]*)?)"$'; then
  echo "ERROR: bytes below its security floor 1.11.1 is in Cargo.lock (RUSTSEC-2026-0007)" >&2
  exit 1
fi
if grep -A1 '^name = "crossbeam-epoch"$' Cargo.lock | grep -qE '^version = "0[.]9[.](([0-9]|1[0-9])([-+][^"]*)?|20-[^"]*)"$'; then
  echo "ERROR: crossbeam-epoch below its security floor 0.9.20 is in Cargo.lock (RUSTSEC-2026-0204)" >&2
  exit 1
fi
if grep -A1 '^name = "faster-hex"$' Cargo.lock | grep -qE '^version = "0[.]10[.]((0)([-+][^"]*)?|1-[^"]*)"$'; then
  echo "ERROR: faster-hex below its security floor 0.10.1 is in Cargo.lock (RUSTSEC-2026-0306)" >&2
  exit 1
fi
if grep -A1 '^name = "memmap2"$' Cargo.lock | grep -qE '^version = "0[.]9[.](([0-9]|10)([-+][^"]*)?|11-[^"]*)"$'; then
  echo "ERROR: memmap2 below its security floor 0.9.11 is in Cargo.lock (RUSTSEC-2026-0186)" >&2
  exit 1
fi
if grep -A1 '^name = "pulldown-cmark"$' Cargo.lock | grep -qE '^version = "0[.]13[.](([0-5])([-+][^"]*)?|6-[^"]*)"$'; then
  echo "ERROR: pulldown-cmark below its security floor 0.13.6 is in Cargo.lock (RUSTSEC-2026-0414, RUSTSEC-2026-0433)" >&2
  exit 1
fi
if grep -A1 '^name = "rustix"$' Cargo.lock | grep -qE '^version = "(1[.]1[.](([0-5])([-+][^"]*)?|6-[^"]*)|1[.]0[.][0-9]+([-+][^"]*)?)"$'; then
  echo "ERROR: rustix below its security floor 1.1.6 is in Cargo.lock (RUSTSEC-2026-0486)" >&2
  exit 1
fi
if grep -A1 '^name = "serde_json"$' Cargo.lock | grep -qE '^version = "1[.]0[.](([0-9]|[1-9][0-9]|1[0-4][0-9]|15[0-6])([-+][^"]*)?|157-[^"]*)"$'; then
  echo "ERROR: serde_json below its security floor 1.0.157 is in Cargo.lock (RUSTSEC-2026-0649, RUSTSEC-2026-0650, RUSTSEC-2026-0659)" >&2
  exit 1
fi
if grep -A1 '^name = "tokio"$' Cargo.lock | grep -qE '^version = "(1[.]51[.](([0-5])([-+][^"]*)?|6-[^"]*)|1[.]46[.][0-9]+([-+][^"]*)?)"$'; then
  echo "ERROR: tokio below its security floor 1.51.6 is in Cargo.lock (RUSTSEC-2026-0386)" >&2
  exit 1
fi
if grep -A1 '^name = "url"$' Cargo.lock | grep -qE '^version = "2[.]5[.](([0-8])([-+][^"]*)?|9-[^"]*)"$'; then
  echo "ERROR: url below its security floor 2.5.9 is in Cargo.lock (RUSTSEC-2026-0592)" >&2
  exit 1
fi
# <<< pkgmgr lock-patch

cargo build --release --locked

mkdir -p "$OUTPUT_DIR/usr/bin"
install -m 755 target/release/hx "$OUTPUT_DIR/usr/bin/hx"

mkdir -p "$OUTPUT_DIR/usr/lib/helix"
rm -rf runtime/grammars/sources
cp -r runtime "$OUTPUT_DIR/usr/lib/helix/runtime"
