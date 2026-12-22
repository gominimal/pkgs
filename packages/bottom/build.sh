#!/bin/sh
set -ex
export CC=gcc
export LD=gcc
export RUSTFLAGS="-C linker=gcc"

export BTM_GENERATE=true
# >>> pkgmgr lock-patch (generated; regenerate with `pkgmgr lock-patch bottom`, never edit)
# security-floors-lock.patch is a cargo-resolved delta against upstream's Cargo.lock; it is
# only valid for the exact lock it was generated from.
echo "7a9abd066808b3657be832c28aff954ad725ac94798129d4a2296b268fff259d  Cargo.lock" | sha256sum -c --status - || {
  echo "ERROR: upstream Cargo.lock changed; run: pkgmgr lock-patch bottom" >&2
  exit 1
}
patch -Np1 -i ./security-floors-lock.patch
# Security floors (version-agnostic): no locked version below a fixed release.
if grep -A1 '^name = "rustix"$' Cargo.lock | grep -qE '^version = "1[.]1[.](([0-5])([-+][^"]*)?|6-[^"]*)"$'; then
  echo "ERROR: rustix below its security floor 1.1.6 is in Cargo.lock (RUSTSEC-2026-0486)" >&2
  exit 1
fi
if grep -A1 '^name = "serde_json"$' Cargo.lock | grep -qE '^version = "1[.]0[.](([0-9]|[1-9][0-9]|1[0-4][0-9]|15[0-6])([-+][^"]*)?|157-[^"]*)"$'; then
  echo "ERROR: serde_json below its security floor 1.0.157 is in Cargo.lock (RUSTSEC-2026-0649, RUSTSEC-2026-0650, RUSTSEC-2026-0659)" >&2
  exit 1
fi
# <<< pkgmgr lock-patch

cargo build --release

mkdir -p $OUTPUT_DIR/usr/bin
cp target/release/btm $OUTPUT_DIR/usr/bin
install -D -m 0755 target/tmp/bottom/completion/btm.bash "$OUTPUT_DIR/usr/share/bash-completion/completions/btm"

# zsh + fish completions (gominimal/inbox#470). bottom's build.rs generates
# bash, zsh, fish (and 4 more) into target/tmp/bottom/completion/ on every
# build via clap_complete; only bash was being installed, and the outputs glob
# only covered bash, so the rest were discarded twice over.
# clap_complete names the zsh file `_btm` already — the command is `btm`, not
# `bottom`, and the completion must be named for the COMMAND.
C=target/tmp/bottom/completion
install -D -m 0644 "$C/_btm"     "$OUTPUT_DIR/usr/share/zsh/site-functions/_btm"
install -D -m 0644 "$C/btm.fish" "$OUTPUT_DIR/usr/share/fish/vendor_completions.d/btm.fish"
[ -s "$OUTPUT_DIR/usr/share/zsh/site-functions/_btm" ]
[ -s "$OUTPUT_DIR/usr/share/fish/vendor_completions.d/btm.fish" ]
head -1 "$OUTPUT_DIR/usr/share/zsh/site-functions/_btm" | grep -qx '#compdef btm'
grep -q 'complete -c' "$OUTPUT_DIR/usr/share/fish/vendor_completions.d/btm.fish"
