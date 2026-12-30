#!/bin/sh
set -ex
export CC=gcc
export LD=gcc
export RUSTFLAGS="-C linker=gcc"

# >>> pkgmgr lock-patch (generated; regenerate with `pkgmgr lock-patch delta`, never edit)
# security-floors-lock.patch is a cargo-resolved delta against upstream's Cargo.lock; it is
# only valid for the exact lock it was generated from.
echo "af4fa5452e091dc7cf3eae576a10b93f7efaf2911cec5cb305dd6d6b7b04a8ad  Cargo.lock" | sha256sum -c --status - || {
  echo "ERROR: upstream Cargo.lock changed; run: pkgmgr lock-patch delta" >&2
  exit 1
}
patch -Np1 -i ./security-floors-lock.patch
# Security floors (version-agnostic): no locked version below a fixed release.
if grep -A1 '^name = "anyhow"$' Cargo.lock | grep -qE '^version = "1[.]0[.](([0-9]|[1-9][0-9]|10[0-2])([-+][^"]*)?|103-[^"]*)"$'; then
  echo "ERROR: anyhow below its security floor 1.0.103 is in Cargo.lock (RUSTSEC-2026-0190)" >&2
  exit 1
fi
if grep -A1 '^name = "libz-sys"$' Cargo.lock | grep -qE '^version = "1[.]1[.](([0-9]|[1-2][0-9]|30)([-+][^"]*)?|31-[^"]*)"$'; then
  echo "ERROR: libz-sys below its security floor 1.1.31 is in Cargo.lock (RUSTSEC-2026-0418)" >&2
  exit 1
fi
if grep -A1 '^name = "rand"$' Cargo.lock | grep -qE '^version = "0[.]8[.](([0-5])([-+][^"]*)?|6-[^"]*)"$'; then
  echo "ERROR: rand below its security floor 0.8.6 is in Cargo.lock (RUSTSEC-2026-0097)" >&2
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
if grep -A1 '^name = "serde_with"$' Cargo.lock | grep -qE '^version = "(3[.]21[.]0-[^"]*|3[.](17|18|19|20)[.][0-9]+([-+][^"]*)?)"$'; then
  echo "ERROR: serde_with below its security floor 3.21.0 is in Cargo.lock (GHSA-7gcf-g7xr-8hxj)" >&2
  exit 1
fi
if grep -A1 '^name = "url"$' Cargo.lock | grep -qE '^version = "2[.]5[.](([0-8])([-+][^"]*)?|9-[^"]*)"$'; then
  echo "ERROR: url below its security floor 2.5.9 is in Cargo.lock (RUSTSEC-2026-0592)" >&2
  exit 1
fi
if grep -A1 '^name = "libz-sys"$' Cargo.lock | grep -qE '^version = "1[.]1[.](([0-9]|[1-2][0-9]|3[0-2])([-+][^"]*)?|33-[^"]*)"$'; then
  echo "ERROR: libz-sys below its security floor 1.1.33 is in Cargo.lock (RUSTSEC-2026-0544)" >&2
  exit 1
fi
if grep -A1 '^name = "time"$' Cargo.lock | grep -qE '^version = "0[.]3[.](([0-9]|[1-3][0-9]|4[0-6])([-+][^"]*)?|47-[^"]*)"$'; then
  echo "ERROR: time below its security floor 0.3.47 is in Cargo.lock (RUSTSEC-2026-0009)" >&2
  exit 1
fi
# <<< pkgmgr lock-patch

RUSTONIG_DYNAMIC_LIBONIG=1 cargo build --locked --release

install -D -m 0755 target/release/delta $OUTPUT_DIR/usr/bin/delta
install -D -m 0755 etc/completion/completion.bash "$OUTPUT_DIR/usr/share/bash-completion/completions/delta"

# zsh + fish completions (gominimal/inbox#470). Upstream ships all three at
# etc/completion/ (completion.bash, completion.fish, completion.zsh); only bash
# was installed. Upstream's names are generic, so they are renamed to the
# command on install.
install -D -m 0644 etc/completion/completion.fish "$OUTPUT_DIR/usr/share/fish/vendor_completions.d/delta.fish"
install -D -m 0644 etc/completion/completion.zsh  "$OUTPUT_DIR/usr/share/zsh/site-functions/_delta"
[ -s "$OUTPUT_DIR/usr/share/fish/vendor_completions.d/delta.fish" ]
[ -s "$OUTPUT_DIR/usr/share/zsh/site-functions/_delta" ]
head -1 "$OUTPUT_DIR/usr/share/zsh/site-functions/_delta" | grep -qx '#compdef delta'
grep -q 'complete -c' "$OUTPUT_DIR/usr/share/fish/vendor_completions.d/delta.fish"
