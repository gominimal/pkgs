#!/bin/sh
set -ex
export CARGO_INCREMENTAL=0
export CC=gcc
export LD=gcc
export RUSTFLAGS="-C linker=gcc --remap-path-prefix=$(pwd)=/builddir --remap-path-prefix=$HOME/.cargo=/cargo -C codegen-units=1"
export CONST_RANDOM_SEED=0   # pin ahash/const-random compile-time seed

# Reproducibility: build.rs compiles the 11 vendored tree-sitter parsers with
# rayon `parsers.par_iter()`, so each cc::Build::compile() emits its
# cargo:rustc-link-lib directive in non-deterministic completion order. That
# randomizes the LINK ORDER of the parser static libs, so the (huge) parser
# tables land at different addresses each build — distributed .rodata/.text/.data
# differences that codegen-units=1 cannot fix. Serialize parser compilation so
# the link directives are emitted in deterministic source order.
sed -i 's/parsers\.par_iter()\.for_each/parsers.iter().for_each/' build.rs
grep -q 'parsers.iter().for_each' build.rs || { echo "ERROR: difftastic par_iter->iter patch did not apply — build.rs changed" >&2; exit 1; }

# >>> pkgmgr lock-patch (generated; regenerate with `pkgmgr lock-patch difftastic`, never edit)
# security-floors-lock.patch is a cargo-resolved delta against upstream's Cargo.lock; it is
# only valid for the exact lock it was generated from.
echo "d5d179a940a4285ddb33727143b07e59fa202d81095091d5aff60368f8b2d92b  Cargo.lock" | sha256sum -c --status - || {
  echo "ERROR: upstream Cargo.lock changed; run: pkgmgr lock-patch difftastic" >&2
  exit 1
}
patch -Np1 -i ./security-floors-lock.patch
# Security floors (version-agnostic): no locked version below a fixed release.
if grep -A1 '^name = "serde_json"$' Cargo.lock | grep -qE '^version = "1[.]0[.](([0-9]|[1-9][0-9]|1[0-4][0-9]|15[0-6])([-+][^"]*)?|157-[^"]*)"$'; then
  echo "ERROR: serde_json below its security floor 1.0.157 is in Cargo.lock (RUSTSEC-2026-0649, RUSTSEC-2026-0650, RUSTSEC-2026-0659)" >&2
  exit 1
fi
# <<< pkgmgr lock-patch

cargo build --release --locked

mkdir -p $OUTPUT_DIR/usr/bin
cp target/release/difft $OUTPUT_DIR/usr/bin
