#!/bin/bash
set -euo pipefail

# The tarball holds paths the built-in extractor rejects, so unpack here.
tar -xzf "v${MINIMAL_ARG_VERSION}.tar.gz"
cd "oh-my-pi-${MINIMAL_ARG_VERSION}"

# All network access happens in these two steps, without the entropy shim.
bun install --frozen-lockfile --ignore-scripts
export CC=gcc
export CXX=g++
export LD=gcc
export CARGO_INCREMENTAL=0
# Upstream pins a nightly for #![feature(alloc_error_hook)], process_setsid and
# -Z flags; the packaged stable rust accepts them with RUSTC_BOOTSTRAP.
export RUSTC_BOOTSTRAP=1
: > rust-toolchain.toml
cargo fetch --locked

# x86-64-v2 floor and generic tuning match upstream's shipped addon; the rest pins
# codegen order, symbol hashes and embedded paths.
case "$(uname -m)" in
  x86_64)
    NATIVE_ARCH=x64
    CPU_FLAGS="-C target-cpu=x86-64-v2 -Z tune-cpu=generic"
    ;;
  aarch64)
    NATIVE_ARCH=arm64
    CPU_FLAGS=""
    ;;
  *) echo "unsupported arch: $(uname -m)" >&2; exit 1 ;;
esac
export RUSTFLAGS="-C linker=gcc -C symbol-mangling-version=v0 $CPU_FLAGS --remap-path-prefix=$(pwd)=/builddir --remap-path-prefix=$HOME/.cargo=/cargo"
patch -p1 -F0 < ../has-work-not-const.patch

# Upstream's .cargo/config.toml sets this to 1; the process environment wins.
export PCRE2_SYS_STATIC=0
export CMAKE_POLICY_VERSION_MINIMUM=3.5

# Upstream's ci profile (thin LTO, 16 codegen units): the release profile's fat LTO
# on one codegen unit is killed by the sandbox memory limit while linking the addon.
# Offline build of the napi addon, with deterministic entropy.
LD_PRELOAD=/usr/lib/minimal/libdetbuild.so \
  cargo build -Z trim-paths --frozen --profile ci --ignore-rust-version -p omp-natives

# pcre2-sys must link the packaged PCRE2. Its bundled copy is archived in
# directory-listing order, which differs between filesystems.
readelf -d target/ci/libpi_natives.so | grep -q 'NEEDED.*libpcre2-8\.so'

ADDON="packages/natives/native/pi_natives.linux-${NATIVE_ARCH}.node"
install -m 755 target/ci/libpi_natives.so "$ADDON"
bun scripts/stamp-native-version.ts --no-sign "$ADDON"

# Compile the CLI and embed the addon into a single executable.
bun --cwd=packages/coding-agent run build

# omp leaves its own update check and self-update alone when manager.json sits two
# directories above its real path, so the binary lives in a managed root and
# usr/bin/omp links to it.
ROOT="$OUTPUT_DIR/usr/libexec/oh-my-pi"
install -Dm755 packages/coding-agent/dist/omp "$ROOT/bin/omp"
printf '{"manager":"minimal","name":"Minimal"}\n' > "$ROOT/manager.json"
mkdir -p "$OUTPUT_DIR/usr/bin"
ln -s ../libexec/oh-my-pi/bin/omp "$OUTPUT_DIR/usr/bin/omp"
install -Dm644 LICENSE "$OUTPUT_DIR/usr/share/doc/oh-my-pi/LICENSE"
{
  cat packages/coding-agent/THIRD-PARTY-NOTICES.txt
  echo
  cat packages/natives/THIRD-PARTY-NOTICES.txt
} > "$OUTPUT_DIR/usr/share/doc/oh-my-pi/THIRD-PARTY-NOTICES.txt"
chmod 644 "$OUTPUT_DIR/usr/share/doc/oh-my-pi/THIRD-PARTY-NOTICES.txt"
