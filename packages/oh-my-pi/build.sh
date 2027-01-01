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
# >>> pkgmgr lock-patch (generated; regenerate with `pkgmgr lock-patch oh-my-pi`, never edit)
# not floored (exception_exists): heapless 0.8.0 RUSTSEC-2026-0574
# not floored (exception_exists): heapless 0.8.0 RUSTSEC-2026-0575
# not floored (exception_exists): heapless 0.8.0 RUSTSEC-2026-0576
# not floored (exception_exists): heapless 0.8.0 RUSTSEC-2026-0577
# not floored (exception_exists): heapless 0.8.0 RUSTSEC-2026-0578
# not floored (exception_exists): heapless 0.8.0 RUSTSEC-2026-0579
# not floored (exception_exists): heapless 0.8.0 RUSTSEC-2026-0580
# not floored (exception_exists): heapless 0.8.0 RUSTSEC-2026-0581
# not floored (exception_exists): heapless 0.8.0 RUSTSEC-2026-0582
# not floored (unreachable): zbus 6.5.0 RUSTSEC-2026-0724
# not floored (unreachable): zbus 6.5.0 RUSTSEC-2026-0740
# not floored (unreachable): zbus 6.5.0 RUSTSEC-2026-0752
# not floored (unreachable): zip 7.4.0 RUSTSEC-2026-0367
# not floored (unreachable): zip 7.4.0 RUSTSEC-2026-0368
# not floored (unreachable): zip 7.4.0 RUSTSEC-2026-0369
# not floored (unreachable): zip 7.4.0 RUSTSEC-2026-0429
# not floored (unreachable): zip 7.4.0 RUSTSEC-2026-0545
# not floored (unreachable): zip 7.4.0 RUSTSEC-2026-0546
# not floored (unreachable): zip 7.4.0 RUSTSEC-2026-0547
# not floored (unreachable): zip 7.4.0 RUSTSEC-2026-0548
# security-floors-lock.patch is a cargo-resolved delta against upstream's Cargo.lock; it is
# only valid for the exact lock it was generated from.
echo "693da255397f4a7f640744900e4e20656d48ab9cfc1693e75df3952c63da62a0  Cargo.lock" | sha256sum -c --status - || {
  echo "ERROR: upstream Cargo.lock changed; run: pkgmgr lock-patch oh-my-pi" >&2
  exit 1
}
patch -Np1 -i ../security-floors-lock.patch
# Security floors (version-agnostic): no locked version below a fixed release.
if grep -A1 '^name = "serde_json"$' Cargo.lock | grep -qE '^version = "1[.]0[.](([0-9]|[1-9][0-9]|1[0-4][0-9]|15[0-6])([-+][^"]*)?|157-[^"]*)"$'; then
  echo "ERROR: serde_json below its security floor 1.0.157 is in Cargo.lock (RUSTSEC-2026-0649, RUSTSEC-2026-0650, RUSTSEC-2026-0659)" >&2
  exit 1
fi
if grep -A1 '^name = "wasmtime"$' Cargo.lock | grep -qE '^version = "36[.]0[.](([0-9]|1[0-9]|2[0-4])([-+][^"]*)?|25-[^"]*)"$'; then
  echo "ERROR: wasmtime below its security floor 36.0.25 is in Cargo.lock (RUSTSEC-2026-0633, RUSTSEC-2026-0634, RUSTSEC-2026-0637, RUSTSEC-2026-0638, RUSTSEC-2026-0639, RUSTSEC-2026-0640, RUSTSEC-2026-0642, RUSTSEC-2026-0646, RUSTSEC-2026-0648, RUSTSEC-2026-0691, RUSTSEC-2026-0693)" >&2
  exit 1
fi
if grep -A1 '^name = "zbus"$' Cargo.lock | grep -qE '^version = "5[.]19[.](([0-2])([-+][^"]*)?|3-[^"]*)"$'; then
  echo "ERROR: zbus below its security floor 5.19.3 is in Cargo.lock (RUSTSEC-2026-0724, RUSTSEC-2026-0740, RUSTSEC-2026-0752)" >&2
  exit 1
fi
if grep -A1 '^name = "zvariant"$' Cargo.lock | grep -qE '^version = "5[.]15[.](([0-1])([-+][^"]*)?|2-[^"]*)"$'; then
  echo "ERROR: zvariant below its security floor 5.15.2 is in Cargo.lock (RUSTSEC-2026-0741)" >&2
  exit 1
fi
# <<< pkgmgr lock-patch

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
