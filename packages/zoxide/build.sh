#!/bin/sh
set -ex

# Source unpacks into cwd via `extract = true` + `strip_prefix` in
# build.ncl — no explicit `cd` needed.

export CC=gcc
export LD=gcc
# Reproducibility: strip absolute build-time paths from the binary
# (source dir AND cargo registry where dep source lives) plus
# disable incremental compilation. Per gominimal/minimal-repro's
# reproducibility-fixes guide.
export RUSTFLAGS="-C linker=gcc --remap-path-prefix=$(pwd)=/builddir --remap-path-prefix=$HOME/.cargo=/cargo"
export CARGO_INCREMENTAL=0

# >>> pkgmgr lock-patch (generated; regenerate with `pkgmgr lock-patch zoxide`, never edit)
# security-floors-lock.patch is a cargo-resolved delta against upstream's Cargo.lock; it is
# only valid for the exact lock it was generated from.
echo "4ed196199a158db8c2bb050a9a26d6089c4fb271273c16a93b48fbbe3148c2c2  Cargo.lock" | sha256sum -c --status - || {
  echo "ERROR: upstream Cargo.lock changed; run: pkgmgr lock-patch zoxide" >&2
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

install -D -m 0755 target/release/zoxide "$OUTPUT_DIR/usr/bin/zoxide"

# Upstream ships pre-generated completions in contrib/completions/ —
# install directly rather than generating at build time (zoxide's
# `init` subcommand is for shell-prompt integration, not completion
# emission).
install -D -m 0644 contrib/completions/zoxide.bash "$OUTPUT_DIR/usr/share/bash-completion/completions/zoxide"
install -D -m 0644 contrib/completions/zoxide.fish "$OUTPUT_DIR/usr/share/fish/vendor_completions.d/zoxide.fish"
install -D -m 0644 contrib/completions/_zoxide     "$OUTPUT_DIR/usr/share/zsh/site-functions/_zoxide"
