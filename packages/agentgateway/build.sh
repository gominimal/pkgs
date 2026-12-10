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
