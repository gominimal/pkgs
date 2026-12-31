#!/bin/bash
set -euo pipefail

export CC=gcc
export CXX=g++
export LD=gcc
# Upstream's release profile already sets codegen-units = 1 and lto = true.
# The C libraries cargo builds (aws-lc, jemalloc, SQLite) get the same prefix
# maps through CFLAGS.
# The environment replaces the flags in upstream .cargo/config.toml, so they are repeated here.
export RUSTFLAGS="--cfg tokio_unstable -C force-frame-pointers -C linker=gcc -C symbol-mangling-version=v0 --remap-path-prefix=$(pwd)=/builddir --remap-path-prefix=$HOME/.cargo=/cargo"
export CFLAGS="-O2 -fno-omit-frame-pointer -mno-omit-leaf-frame-pointer -ffile-prefix-map=$(pwd)=/builddir -ffile-prefix-map=$HOME/.cargo=/cargo -gno-record-gcc-switches"
export CXXFLAGS="$CFLAGS"
export CARGO_INCREMENTAL=0

# >>> pkgmgr lock-patch (generated; regenerate with `pkgmgr lock-patch agentgateway`, never edit)
# not floored (dev_only): rmcp 0.10.0 GHSA-33f5-2c5q-wgwj
# not floored (dev_only): rmcp 0.10.0 GHSA-9g45-5xwm-f3wc
# not floored (dev_only): rmcp 0.10.0 GHSA-9pj6-vhgr-3mwh
# not floored (dev_only): rmcp 0.10.0 GHSA-c9xm-49cp-xcr9
# not floored (dev_only): rmcp 0.10.0 RUSTSEC-2026-0140
# not floored (dev_only): rmcp 0.10.0 RUSTSEC-2026-0189
# not floored (dev_only): rmcp 0.10.0 RUSTSEC-2026-0462
# security-floors-lock.patch is a cargo-resolved delta against upstream's Cargo.lock; it is
# only valid for the exact lock it was generated from.
echo "fc4dbea0c7a2a8cc59534ec2b0debf990979072c13f8cc717b19fefc91b795e5  Cargo.lock" | sha256sum -c --status - || {
  echo "ERROR: upstream Cargo.lock changed; run: pkgmgr lock-patch agentgateway" >&2
  exit 1
}
patch -Np1 -i ./security-floors-lock.patch
# Security floors (version-agnostic): no locked version below a fixed release.
if grep -A1 '^name = "crypto-bigint"$' Cargo.lock | grep -qE '^version = "0[.]7[.](([0-5])([-+][^"]*)?|6-[^"]*)"$'; then
  echo "ERROR: crypto-bigint below its security floor 0.7.6 is in Cargo.lock (RUSTSEC-2026-0387)" >&2
  exit 1
fi
if grep -A1 '^name = "ctutils"$' Cargo.lock | grep -qE '^version = "0[.]4[.](([0-3])([-+][^"]*)?|4-[^"]*)"$'; then
  echo "ERROR: ctutils below its security floor 0.4.4 is in Cargo.lock (RUSTSEC-2026-0385)" >&2
  exit 1
fi
if grep -A1 '^name = "libsqlite3-sys"$' Cargo.lock | grep -qE '^version = "(0[.]39[.]0-[^"]*|0[.]37[.][0-9]+([-+][^"]*)?)"$'; then
  echo "ERROR: libsqlite3-sys below its security floor 0.39.0 is in Cargo.lock (RUSTSEC-2026-0459)" >&2
  exit 1
fi
if grep -A1 '^name = "pulldown-cmark"$' Cargo.lock | grep -qE '^version = "0[.]13[.](([0-5])([-+][^"]*)?|6-[^"]*)"$'; then
  echo "ERROR: pulldown-cmark below its security floor 0.13.6 is in Cargo.lock (RUSTSEC-2026-0414, RUSTSEC-2026-0433)" >&2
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
# <<< pkgmgr lock-patch

# All network access happens here, with real entropy: crates and the five git
# revisions Cargo.toml patches in are fetched and checked against Cargo.lock
# before the shim below is loaded.
cargo fetch --locked

# Deterministic build-time entropy (packages/detbuild) for the offline build
# only; `--frozen` refuses any network access. The `ui` feature stays off: the
# admin UI needs a Node and pnpm build, and without ui/dist the binary embeds
# no UI assets.
LD_PRELOAD=/usr/lib/minimal/libdetbuild.so cargo build --frozen --release -p agentgateway-app

install -Dm755 target/release/agentgateway "$OUTPUT_DIR/usr/bin/agentgateway"

# runtime_deps is glibc + libgcc; fail closed if the binary ever NEEDs anything else.
needed=$(readelf -d "$OUTPUT_DIR/usr/bin/agentgateway" | sed -n 's/.*Shared library: \[\(.*\)\]/\1/p')
echo "$needed"
if grep -vxE 'libc\.so\.6|libm\.so\.6|libgcc_s\.so\.1|ld-linux-(x86-64|aarch64)\.so\.[12]' <<<"$needed"; then
  echo "ERROR: agentgateway NEEDs a library outside glibc and libgcc_s (above)" >&2
  exit 1
fi

# For comparing two builds of the same spec (the reproducibility check).
echo "agentgateway binary: $(sha256sum "$OUTPUT_DIR/usr/bin/agentgateway" | cut -d' ' -f1)"
