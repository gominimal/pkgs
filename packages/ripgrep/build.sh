#!/bin/sh
set -ex
export CC=gcc
export LD=gcc
export RUSTFLAGS="-C linker=gcc --remap-path-prefix=$(pwd)=/builddir --remap-path-prefix=$HOME/.cargo=/cargo"

# >>> pkgmgr lock-patch (generated; regenerate with `pkgmgr lock-patch ripgrep`, never edit)
# security-floors-lock.patch is a cargo-resolved delta against upstream's Cargo.lock; it is
# only valid for the exact lock it was generated from.
echo "4216c9689e2f80812a51abde30731dbbf5f36d404fda3945bb50f10973336361  Cargo.lock" | sha256sum -c --status - || {
  echo "ERROR: upstream Cargo.lock changed; run: pkgmgr lock-patch ripgrep" >&2
  exit 1
}
patch -Np1 -i ./security-floors-lock.patch
# Security floors (version-agnostic): no locked version below a fixed release.
if grep -A1 '^name = "serde_json"$' Cargo.lock | grep -qE '^version = "1[.]0[.](([0-9]|[1-9][0-9]|1[0-4][0-9]|15[0-6])([-+][^"]*)?|157-[^"]*)"$'; then
  echo "ERROR: serde_json below its security floor 1.0.157 is in Cargo.lock (RUSTSEC-2026-0649, RUSTSEC-2026-0650, RUSTSEC-2026-0659)" >&2
  exit 1
fi
# <<< pkgmgr lock-patch

cargo build --locked --release

mkdir -p $OUTPUT_DIR/usr/bin
cp target/release/rg $OUTPUT_DIR/usr/bin

mkdir -p $OUTPUT_DIR/usr/share/bash-completion/completions
target/release/rg --generate complete-bash > $OUTPUT_DIR/usr/share/bash-completion/completions/rg

# zsh + fish completions (gominimal/inbox#470). rg's generator takes
# `complete-<shell>`, not a bare shell name. The command is `rg`, not
# `ripgrep`, and the completion must be named for the COMMAND.
mkdir -p "$OUTPUT_DIR/usr/share/zsh/site-functions" "$OUTPUT_DIR/usr/share/fish/vendor_completions.d"
target/release/rg --generate complete-zsh  > "$OUTPUT_DIR/usr/share/zsh/site-functions/_rg"
target/release/rg --generate complete-fish > "$OUTPUT_DIR/usr/share/fish/vendor_completions.d/rg.fish"
[ -s "$OUTPUT_DIR/usr/share/zsh/site-functions/_rg" ]
[ -s "$OUTPUT_DIR/usr/share/fish/vendor_completions.d/rg.fish" ]
head -1 "$OUTPUT_DIR/usr/share/zsh/site-functions/_rg" | grep -qx '#compdef rg'
grep -q '__rg' "$OUTPUT_DIR/usr/share/fish/vendor_completions.d/rg.fish"
