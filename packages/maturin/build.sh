#!/bin/bash
set -eu

export CC=gcc
export LD=gcc
export RUSTFLAGS="-C linker=gcc --remap-path-prefix=$(pwd)=/builddir --remap-path-prefix=$HOME/.cargo=/cargo"

# Build without the upload and cross-compile features. They are the only users
# of the HTTP client, which would compile webpki-roots into the binary. This
# package is the PEP 517 build backend; publishing is left to other tools.
FEATURES="cli-completion,scaffolding,sbom,auditwheel"
tree=$(cargo tree --locked --no-default-features --features "$FEATURES" -e normal --prefix none)
grep -q '^maturin ' <<<"$tree" || {
  echo "ERROR: cargo tree did not print maturin's dependency tree" >&2
  exit 1
}
if grep -E '^(webpki-roots|webpki-root-certs|rustls|ureq|native-tls) ' <<<"$tree"; then
  echo "maturin: a TLS client or an embedded trust store is in the dependency tree" >&2
  exit 1
fi
cargo build --release --locked --no-default-features --features "$FEATURES"

# The binary, then the Python module that pip and build call (PEP 517).
mkdir -p "$OUTPUT_DIR/usr/bin"
cp target/release/maturin "$OUTPUT_DIR/usr/bin/maturin"

SITE="$OUTPUT_DIR/usr/lib/python$(python3 -c 'import sys; print("%d.%d" % sys.version_info[:2])')/site-packages"
mkdir -p "$SITE"
cp -r maturin "$SITE/maturin"
rm -f "$SITE/maturin/bootstrap.py"
rm -rf "$SITE/maturin/__pycache__"
