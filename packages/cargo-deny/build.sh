#!/bin/bash
set -euo pipefail

export CC=gcc
export LD=gcc
# Reproducibility: v0 mangling (legacy mangling hashes the session into symbol
# names) and both source and cargo-home paths remapped out of the binary, for
# Rust and for the C in ring and zstd-sys. codegen-units=1 is also in upstream's
# release profile; set here, the build doesn't depend on it.
export RUSTFLAGS="-C linker=gcc -C codegen-units=1 -C symbol-mangling-version=v0 --remap-path-prefix=$(pwd)=/builddir --remap-path-prefix=$HOME/.cargo=/cargo"
export CFLAGS="-O2 -gno-record-gcc-switches -ffile-prefix-map=$(pwd)=/builddir -ffile-prefix-map=$HOME/.cargo=/cargo"
export CARGO_INCREMENTAL=0

# >>> pkgmgr lock-patch (generated; regenerate with `pkgmgr lock-patch cargo-deny`, never edit)
# security-floors-lock.patch is a cargo-resolved delta against upstream's Cargo.lock; it is
# only valid for the exact lock it was generated from.
echo "768dcb312952d9dbf1464fa3c48514c477d9f4d62f4145aadf5d9aef2a268ad6  Cargo.lock" | sha256sum -c --status - || {
  echo "ERROR: upstream Cargo.lock changed; run: pkgmgr lock-patch cargo-deny" >&2
  exit 1
}
patch -Np1 -i ./security-floors-lock.patch
# Security floors (version-agnostic): no locked version below a fixed release.
if grep -A1 '^name = "serde_json"$' Cargo.lock | grep -qE '^version = "1[.]0[.](([0-9]|[1-9][0-9]|1[0-4][0-9]|15[0-6])([-+][^"]*)?|157-[^"]*)"$'; then
  echo "ERROR: serde_json below its security floor 1.0.157 is in Cargo.lock (RUSTSEC-2026-0649, RUSTSEC-2026-0650, RUSTSEC-2026-0659)" >&2
  exit 1
fi
# <<< pkgmgr lock-patch

# All network access happens here, with real entropy: crates are fetched and
# checked against Cargo.lock before the shim below is loaded.
cargo fetch --locked

# cargo-deny makes no TLS connections itself: `git` and `cargo` do that for it.
# ureq and webpki-roots are only in Cargo.lock for upstream's tests. Fail if
# a TLS client or an embedded trust store reaches the shipped binary.
tree=$(cargo tree --frozen -e normal --prefix none)
grep -q '^cargo-deny ' <<<"$tree" || {
  echo "ERROR: cargo tree did not print cargo-deny's dependency tree" >&2
  exit 1
}
if grep -E '^(webpki-roots|webpki-root-certs|rustls|ureq|reqwest|native-tls|openssl) ' <<<"$tree"; then
  echo "ERROR: a TLS client or an embedded trust store is in cargo-deny's dependency tree" >&2
  exit 1
fi

# Deterministic build-time entropy (packages/detbuild) for the offline build only;
# `--frozen` refuses any network access.
LD_PRELOAD=/usr/lib/minimal/libdetbuild.so cargo build --frozen --release --bin cargo-deny

install -Dm755 target/release/cargo-deny "$OUTPUT_DIR/usr/bin/cargo-deny"

# runtime_deps is glibc + libgcc (libgcc_s, for unwinding); fail closed if the binary
# ever NEEDs anything else.
needed=$(readelf -d "$OUTPUT_DIR/usr/bin/cargo-deny" | sed -n 's/.*Shared library: \[\(.*\)\]/\1/p')
echo "$needed"
for lib in $needed; do
  case "$lib" in
    libc.so.6 | libm.so.6 | libgcc_s.so.1 | ld-linux-*) ;;
    *) echo "ERROR: cargo-deny needs $lib, which runtime_deps does not carry" >&2; exit 1 ;;
  esac
done
