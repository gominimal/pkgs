#!/bin/sh
set -ex
export CC=gcc
export LD=gcc
export RUSTFLAGS="-C linker=gcc"

# >>> pkgmgr lock-patch (generated; regenerate with `pkgmgr lock-patch procs`, never edit)
# security-floors-lock.patch is a cargo-resolved delta against upstream's Cargo.lock; it is
# only valid for the exact lock it was generated from.
echo "3f920f07de5b75726c6e064fbf36b71e11b95daf55b4ce2dcd957067b5cb704f  Cargo.lock" | sha256sum -c --status - || {
  echo "ERROR: upstream Cargo.lock changed; run: pkgmgr lock-patch procs" >&2
  exit 1
}
patch -Np1 -i ./security-floors-lock.patch
# Security floors (version-agnostic): no locked version below a fixed release.
if grep -A1 '^name = "anyhow"$' Cargo.lock | grep -qE '^version = "1[.]0[.](([0-9]|[1-9][0-9]|10[0-2])([-+][^"]*)?|103-[^"]*)"$'; then
  echo "ERROR: anyhow below its security floor 1.0.103 is in Cargo.lock (RUSTSEC-2026-0190)" >&2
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
if grep -A1 '^name = "tokio"$' Cargo.lock | grep -qE '^version = "(1[.]53[.](([0-2])([-+][^"]*)?|3-[^"]*)|1[.]52[.][0-9]+([-+][^"]*)?)"$'; then
  echo "ERROR: tokio below its security floor 1.53.3 is in Cargo.lock (RUSTSEC-2026-0386)" >&2
  exit 1
fi
if grep -A1 '^name = "url"$' Cargo.lock | grep -qE '^version = "2[.]5[.](([0-8])([-+][^"]*)?|9-[^"]*)"$'; then
  echo "ERROR: url below its security floor 2.5.9 is in Cargo.lock (RUSTSEC-2026-0592)" >&2
  exit 1
fi
# <<< pkgmgr lock-patch

cargo build --locked --release

install -D -m 0755 target/release/procs $OUTPUT_DIR/usr/bin/procs

mkdir -p $OUTPUT_DIR/usr/share/bash-completion/completions
target/release/procs --gen-completion-out bash > $OUTPUT_DIR/usr/share/bash-completion/completions/procs

# zsh + fish completions (gominimal/inbox#470). procs uses --gen-completion-out
# (not --completions); verified all three shells emit correct content.
mkdir -p "$OUTPUT_DIR/usr/share/zsh/site-functions" "$OUTPUT_DIR/usr/share/fish/vendor_completions.d"
target/release/procs --gen-completion-out zsh  > "$OUTPUT_DIR/usr/share/zsh/site-functions/_procs"
target/release/procs --gen-completion-out fish > "$OUTPUT_DIR/usr/share/fish/vendor_completions.d/procs.fish"
[ -s "$OUTPUT_DIR/usr/share/zsh/site-functions/_procs" ]
[ -s "$OUTPUT_DIR/usr/share/fish/vendor_completions.d/procs.fish" ]
head -1 "$OUTPUT_DIR/usr/share/zsh/site-functions/_procs" | grep -qx '#compdef procs'
grep -q 'complete -c' "$OUTPUT_DIR/usr/share/fish/vendor_completions.d/procs.fish"
