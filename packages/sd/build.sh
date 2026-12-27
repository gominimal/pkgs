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

# >>> pkgmgr lock-patch (generated; regenerate with `pkgmgr lock-patch sd`, never edit)
# not floored (dev_only): anyhow 1.0.75 RUSTSEC-2026-0190
# not floored (dev_only): rand 0.8.5 RUSTSEC-2026-0097
# security-floors-lock.patch is a cargo-resolved delta against upstream's Cargo.lock; it is
# only valid for the exact lock it was generated from.
echo "f39a765ca39112eab6341fb8375681f59ced014c0e0a4a1c772f6fd62318b9e2  Cargo.lock" | sha256sum -c --status - || {
  echo "ERROR: upstream Cargo.lock changed; run: pkgmgr lock-patch sd" >&2
  exit 1
}
patch -Np1 -i ./security-floors-lock.patch
# Security floors (version-agnostic): no locked version below a fixed release.
if grep -A1 '^name = "anstream"$' Cargo.lock | grep -qE '^version = "0[.]6[.](([0-7])([-+][^"]*)?|8-[^"]*)"$'; then
  echo "ERROR: anstream below its security floor 0.6.8 is in Cargo.lock (RUSTSEC-2024-0404)" >&2
  exit 1
fi
if grep -A1 '^name = "crossbeam-epoch"$' Cargo.lock | grep -qE '^version = "0[.]9[.](([0-9]|1[0-9])([-+][^"]*)?|20-[^"]*)"$'; then
  echo "ERROR: crossbeam-epoch below its security floor 0.9.20 is in Cargo.lock (RUSTSEC-2026-0204)" >&2
  exit 1
fi
# <<< pkgmgr lock-patch

# sd is a cargo workspace; the binary lives in the sd-cli member.
cargo build --locked --release -p sd-cli

install -D -m 0755 target/release/sd "$OUTPUT_DIR/usr/bin/sd"

# Upstream ships pre-generated completions in gen/completions/ — use
# those rather than a `sd completions <shell>` subcommand (sd doesn't
# have one) or a runtime-generation step.
install -D -m 0644 gen/completions/sd.bash  "$OUTPUT_DIR/usr/share/bash-completion/completions/sd"
install -D -m 0644 gen/completions/sd.fish  "$OUTPUT_DIR/usr/share/fish/vendor_completions.d/sd.fish"
install -D -m 0644 gen/completions/_sd      "$OUTPUT_DIR/usr/share/zsh/site-functions/_sd"
