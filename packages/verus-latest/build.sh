#!/bin/sh
# Build Verus (rust_verify + vstd) offline and install it as a self-contained
# tree at /usr/lib/verus:
#
#   verus, rust_verify, cargo-verus, libvstd.rlib, vstd.vir, builtin libs ...
#   toolchain/   the pinned Rust (build.ncl `rust`) WITH rustc-dev
#                (rust_verify is a rustc driver), private so it never
#                shadows the system rust
#
# /usr/bin/verus and /usr/bin/cargo-verus are wrappers: VERUS_USE_RUSTUP=0
# (no rustup in Minimal), VERUS_Z3_PATH at the pinned z3-4.16.0, and the
# toolchain's lib on LD_LIBRARY_PATH for rust_verify.
set -eu
version="$MINIMAL_ARG_VERSION"
sha="$MINIMAL_ARG_SHA"
rust="$MINIMAL_ARG_RUST"
SRCROOT=$(pwd)
VDIR="$OUTPUT_DIR/usr/lib/verus"
TC="$VDIR/toolchain"

# 1. The toolchain, from the official component tarballs (extract = false).
mkdir -p "$TC" /tmp/verus-tc
for f in *-"$rust"-*.tar.xz; do
  tar -xof "$f" -C /tmp/verus-tc
done
for inst in /tmp/verus-tc/*/install.sh; do
  ( cd "$(dirname "$inst")" && ./install.sh --prefix="$TC" --disable-ldconfig )
done
for f in "$TC"/lib/rustlib/manifest-* "$TC"/lib/rustlib/install.log \
         "$TC"/lib/rustlib/rust-installer-version "$TC"/lib/rustlib/uninstall.sh \
         "$TC"/bin/rust-gdb "$TC"/bin/rust-gdbgui "$TC"/bin/rust-lldb; do
  if [ -e "$f" ]; then rm "$f"; fi
done
# rustc-dev's second librustc_driver (lib/rustlib/<target>/lib) is what
# LD_LIBRARY_PATH-loaded build scripts pick up; its $ORIGIN/../lib has no
# libLLVM in a private prefix. Same fix as packages/kani.
for d in "$TC"/lib/rustlib/*/lib; do
  [ -e "$d"/librustc_driver-*.so ] || continue
  for llvm in "$TC"/lib/libLLVM*; do
    ln -s "../../../$(basename "$llvm")" "$d/$(basename "$llvm")"
  done
done
export PATH="$TC/bin:$PATH"

cd source

# 2. Offline crates.
tar -xof "$SRCROOT/verus-vendor-$version.tar.gz"
cat >> .cargo/config.toml <<'CFG'

[source.crates-io]
replace-with = "vendored-sources"

[source."git+https://github.com/utaal/getopts.git?branch=parse-partial"]
git = "https://github.com/utaal/getopts.git"
branch = "parse-partial"
replace-with = "vendored-sources"

[source.vendored-sources]
directory = "vendor"
CFG
# Reproducibility: extend the config's own rustflags list (RUSTFLAGS would
# replace it, dropping Verus's required --cfg flags).
sed -i "s|^rustflags = \[|rustflags = [ \"--remap-path-prefix=$SRCROOT=/builddir\",|" .cargo/config.toml
grep -q "remap-path-prefix=$SRCROOT" .cargo/config.toml

# 3. cargo-verus's toolchain manifest for THIS release. `cargo verus new` and
#    `cargo verus verify` look `verus --version` up in a table that
#    cargo-verus/build.rs compiles in from cargo-verus/toolchain-manifests/*.toml.
#    A release tag only carries the manifests of EARLIER releases: upstream's
#    release workflow (.github/workflows/build.yml) runs `create-manifest` just
#    before building the release binaries, and commits the file to main only
#    afterwards. Without this step a source build fails `cargo verus new` with
#    "no known toolchain manifest for Verus version ...".
#    create-manifest reads the version from git, which here is the throwaway
#    repo below, so write the same file from the same sources it reads:
#    vstd/Cargo.toml's version (the crates.io vstd published for this release)
#    and the solver pins in cargo-verus-toolchains/src/external_deps.rs.
manifest="cargo-verus/toolchain-manifests/$version.toml"
vstd_version=$(sed -n 's/^version = "\(.*\)"$/\1/p' vstd/Cargo.toml | head -n 1)
ext_dep() {
  sed -n "s/^pub const $1: &str = \"\(.*\)\";\$/\1/p" cargo-verus-toolchains/src/external_deps.rs
}
z3_pin=$(ext_dep Z3_VERSION)
cvc5_pin=$(ext_dep CVC5_VERSION)
singular_pin=$(ext_dep SINGULAR_VERSION)
for v in "$vstd_version" "$z3_pin" "$cvc5_pin" "$singular_pin"; do
  [ -n "$v" ] || { echo "toolchain manifest: a field did not parse" >&2; exit 1; }
done
[ "$z3_pin" = "$MINIMAL_ARG_Z3" ] || { echo "verus pins z3 $z3_pin, build.ncl says $MINIMAL_ARG_Z3" >&2; exit 1; }
if [ -e "$manifest" ]; then
  # A later upstream tag may already carry it; then it must agree.
  grep -qx "vstd = \"$vstd_version\"" "$manifest"
else
  printf 'verus = "%s"\nvstd = "%s"\nz3 = "%s"\ncvc5 = "%s"\nsingular = "%s"\n' \
    "$version" "$vstd_version" "$z3_pin" "$cvc5_pin" "$singular_pin" > "$manifest"
fi

# 4. Verus's build scripts read version info from git unconditionally
#    (cargo-verus-toolchains/src/versions.rs). Give them a throwaway repo with
#    fixed dates; the real version, sha and toolchain are pinned through
#    Verus's own VARGO_BUILD_* / VARGO_TOOLCHAIN overrides.
# The release date, from the version (0.YYYY.MM.DD.<sha>).
release_date=$(echo "$version" | cut -d. -f2-4 | tr . -)
git init -q .
git add -A
GIT_AUTHOR_NAME=minimal GIT_AUTHOR_EMAIL=build@minimal.dev \
GIT_COMMITTER_NAME=minimal GIT_COMMITTER_EMAIL=build@minimal.dev \
GIT_AUTHOR_DATE="${release_date}T00:00:00Z" GIT_COMMITTER_DATE="${release_date}T00:00:00Z" \
  git commit -q -m "verus $version"
export VARGO_BUILD_VERSION="$version"
export VARGO_BUILD_SHA="$sha"
case "$(uname -m)" in
  x86_64)  triple=x86_64-unknown-linux-gnu ;;
  aarch64) triple=aarch64-unknown-linux-gnu ;;
esac
export VARGO_TOOLCHAIN="$rust-$triple"
export VERUS_USE_RUSTUP=0
# verus/build.rs runs `rustup show active-toolchain` unconditionally, only to
# embed the toolchain NAME (used for `rustup run`, which VERUS_USE_RUSTUP=0
# skips). A build-time shim answers that one query; it is not installed.
mkdir -p /tmp/verus-shim
cat > /tmp/verus-shim/rustup <<'SHIM'
#!/bin/sh
if [ "$1 $2" = "show active-toolchain" ]; then
  echo "$VARGO_TOOLCHAIN (default)"
  exit 0
fi
echo "rustup shim: unsupported: $*" >&2
exit 1
SHIM
chmod 755 /tmp/verus-shim/rustup
export PATH="/tmp/verus-shim:$PATH"

export CARGO_HOME="$SRCROOT/.cargo-home"
export CARGO_NET_OFFLINE=true
export CC=gcc
export CARGO_TARGET_X86_64_UNKNOWN_LINUX_GNU_LINKER=gcc
export CARGO_TARGET_AARCH64_UNKNOWN_LINUX_GNU_LINKER=gcc
# rust_verify links librustc_driver dynamically; when cargo-verus runs it to
# verify vstd, it must find the private toolchain's libs.
export LD_LIBRARY_PATH="$TC/lib"

# vstd is VERIFIED during the build, with z3 at source/z3 (.cargo/config.toml).
ln -s "$(command -v "z3-$MINIMAL_ARG_Z3")" z3

# 5. Upstream's "Build with Cargo" steps (BUILD.md).
# tools/bump_crate_versions is a maintainers' crate-publishing tool and the only
# member that pulls in openssl-sys; nothing installed depends on it.
# Deterministic build-time entropy, the shim zola and nushell already use: interposes
# getrandom/getentropy so build.rs / proc-macro / rustc-internal HashMaps iterate in the
# same order every build. It wraps only the BUILD; the produced binaries are unaffected.
cat > /tmp/detrand.c <<'SHIM'
#include <stddef.h>
#include <sys/types.h>
ssize_t getrandom(void *buf, size_t n, unsigned int flags) {
    unsigned char *p = buf; size_t i;
    for (i = 0; i < n; i++) p[i] = (unsigned char)(0xA5 ^ (i * 157));
    return (ssize_t)n;
}
int getentropy(void *buf, size_t n) { getrandom(buf, n, 0); return 0; }
SHIM
gcc -shared -fPIC -O2 -o /tmp/detrand.so /tmp/detrand.c
LD_PRELOAD=/tmp/detrand.so cargo build --locked --release --workspace --exclude bump_crate_versions
LD_PRELOAD=/tmp/detrand.so cargo run --locked --release -p cargo-verus -- build --release --manifest-path vstd/Cargo.toml

mkdir -p "$VDIR"
cp -R target-verus/release/. "$VDIR/"
# Cargo's bookkeeping came along with the release dir: .fingerprint/ carries build
# timestamps and dep-info hashes that differ on every build (2026-10 prod-pair diff:
# 31 of the 33 differing files), incremental/ and build/ hold compiler scratch, the
# .d files are make-style dep lists with build paths. verus loads none of them.
rm -r -f "$VDIR/.fingerprint" "$VDIR/incremental" "$VDIR/build"
find "$VDIR" -maxdepth 2 -name '*.d' -type f -delete

# 6. PATH wrappers.
mkdir -p "$OUTPUT_DIR/usr/bin"
for b in verus cargo-verus; do
  cat > "$OUTPUT_DIR/usr/bin/$b" <<WRAP
#!/bin/sh
export VERUS_USE_RUSTUP=0
export VERUS_Z3_PATH="\${VERUS_Z3_PATH:-/usr/bin/z3-$MINIMAL_ARG_Z3}"
export LD_LIBRARY_PATH="/usr/lib/verus/toolchain/lib\${LD_LIBRARY_PATH:+:\$LD_LIBRARY_PATH}"
export PATH="/usr/lib/verus/toolchain/bin:\$PATH"
# cargo-verus runs \$CARGO when set, and an outer \`cargo verus\` sets it to
# whichever cargo is first on the user's PATH; use the one matching rust_verify.
export CARGO=/usr/lib/verus/toolchain/bin/cargo
export CARGO_TARGET_X86_64_UNKNOWN_LINUX_GNU_LINKER="\${CARGO_TARGET_X86_64_UNKNOWN_LINUX_GNU_LINKER:-gcc}"
export CARGO_TARGET_AARCH64_UNKNOWN_LINUX_GNU_LINKER="\${CARGO_TARGET_AARCH64_UNKNOWN_LINUX_GNU_LINKER:-gcc}"
exec /usr/lib/verus/$b "\$@"
WRAP
  chmod 755 "$OUTPUT_DIR/usr/bin/$b"
done
