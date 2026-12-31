#!/usr/bin/env bash
set -euo pipefail

export CC=gcc
export LD=gcc
export RUSTFLAGS="-C linker=gcc --remap-path-prefix=$(pwd)=/builddir --remap-path-prefix=$HOME/.cargo=/cargo"

# >>> pkgmgr lock-patch (generated; regenerate with `pkgmgr lock-patch broot`, never edit)
# security-floors-lock.patch is a cargo-resolved delta against upstream's Cargo.lock; it is
# only valid for the exact lock it was generated from.
echo "a7f2a8d5c8cea1544fba2a019b17f94c428e8e0a74588e50f79ec86244d72d21  Cargo.lock" | sha256sum -c --status - || {
  echo "ERROR: upstream Cargo.lock changed; run: pkgmgr lock-patch broot" >&2
  exit 1
}
patch -Np1 -i ./security-floors-lock.patch
# Security floors (version-agnostic): no locked version below a fixed release.
if grep -A1 '^name = "time"$' Cargo.lock | grep -qE '^version = "0[.]3[.](([0-9]|[1-3][0-9]|4[0-6])([-+][^"]*)?|47-[^"]*)"$'; then
  echo "ERROR: time below its security floor 0.3.47 is in Cargo.lock (RUSTSEC-2026-0009)" >&2
  exit 1
fi
# <<< pkgmgr lock-patch

# build.rs writes the shell completions into its OUT_DIR, which lives in cargo's build-dir. That
# layout is internal and changed in cargo 1.100 (build/broot-<hash>/out became
# build/broot/<hash>/out), so take OUT_DIR from cargo's build-script-executed JSON message, the
# interface cargo's changelog points tools at. Rendered diagnostics still go to stderr.
cargo build --locked --release --message-format=json-render-diagnostics > cargo-messages.jsonl

install -D -m 0755 target/release/broot "$OUTPUT_DIR/usr/bin/broot"

completion_dir=$(grep '"reason":"build-script-executed"' cargo-messages.jsonl \
  | grep '"package_id":"[^"]*broot[@# ]' | grep -o '"out_dir":"[^"]*"' \
  | sed 's/^"out_dir":"//; s/"$//' | head -n1 || true)
# The outputs below declare all three files: fail here, with the reason, rather than ship none.
[[ -n "$completion_dir" && -f "$completion_dir/broot.bash" ]] || {
  echo "broot: FATAL no completions; build-script out_dir='${completion_dir}'" >&2
  exit 1
}
install -D -m 0644 "$completion_dir/broot.bash" "$OUTPUT_DIR/usr/share/bash-completion/completions/broot"
install -D -m 0644 "$completion_dir/broot.fish" "$OUTPUT_DIR/usr/share/fish/vendor_completions.d/broot.fish"
install -D -m 0644 "$completion_dir/_broot"     "$OUTPUT_DIR/usr/share/zsh/site-functions/_broot"
