#!/bin/bash
set -euo pipefail

cd codex-rs

export CC=gcc
export LD=gcc
# Upstream's release profile (lto = "thin", codegen-units = 4) is kept. It is reproducible
# because of the detbuild entropy shim below; ThinLTO's `.llvm.<hash>` names churned
# without it (gominimal/inbox#253). Don't put `-C codegen-units=1` back in RUSTFLAGS for
# reproducibility: it applies to every crate (~1070) and roughly doubles the build.
# v0 mangling stays (the other half of the nushell / difftastic fix).
# No line tables, stripped symbols: upstream keeps them only so its own packaging can
# archive sidecar symbols before stripping. Panic locations are still embedded strings,
# so the source and cargo-home paths stay remapped.
export CARGO_PROFILE_RELEASE_DEBUG=0
export CARGO_PROFILE_RELEASE_STRIP=symbols
export RUSTFLAGS="-C linker=gcc -C symbol-mangling-version=v0 --remap-path-prefix=$(pwd)=/builddir --remap-path-prefix=$HOME/.cargo=/cargo"

# Link pkgs' C libraries instead of the copies vendored in -sys crates: the versions are
# the same, and a fix to pkgs' sqlite / zstd / oniguruma / bzip2 then reaches codex
# through the one shared copy. Each crate falls back to its bundled copy silently when
# pkg-config fails, so the NEEDED check after the build fails closed if any of them did.
# aws-lc-sys, ring and tree-sitter have no system-library option and stay bundled.
export LIBSQLITE3_SYS_USE_PKG_CONFIG=1 # libsqlite3-sys 0.39: bundled bindings are for 3.54.1
export ZSTD_SYS_USE_PKG_CONFIG=1       # zstd-sys 2.0.16+zstd.1.5.7
export RUSTONIG_SYSTEM_LIBONIG=1       # onig_sys 69.9: needs oniguruma >= 6.9.3
# bzip2-sys probes pkg-config `bzip2`, but bzip2 1.0.8 ships no bzip2.pc; describe
# pkgs' libbz2 (in /usr/lib) to it.
pcdir=$(mktemp -d)
printf 'Name: bzip2\nDescription: bzip2 compression library\nVersion: 1.0.8\nLibs: -lbz2\nCflags:\n' > "$pcdir/bzip2.pc"
export PKG_CONFIG_PATH="$pcdir${PKG_CONFIG_PATH:+:$PKG_CONFIG_PATH}"

# OpenSSL 4: openssl-sys before 0.9.114 panics in its build script on OpenSSL 4.x.
# Upstream's lock carries a new enough one since 0.169.0 (0.9.118), so the lock patch
# that moved it to 0.9.117 is gone; fail closed if a release ever ships an older one.
osys=$(grep -A1 '^name = "openssl-sys"$' Cargo.lock | sed -n 's/^version = "\(.*\)"$/\1/p')
case "$osys" in
  0.9.*) [ "${osys#0.9.}" -ge 114 ] 2>/dev/null ;;
  0.[1-9][0-9].* | [1-9]*.*) true ;;
  *) false ;;
esac || {
  echo "ERROR: Cargo.lock's openssl-sys ($osys) predates 0.9.114 and fails on OpenSSL 4" >&2
  exit 1
}

# Code Mode (codex-code-mode-host) runs JavaScript in V8 through the `v8` crate, which
# the workspace takes from OpenAI's rusty_v8 fork as a git [patch] with Chromium
# submodules; its build script downloads a prebuilt V8 with no checksum. Point the
# [patch] at the pinned source archive instead (the crate alone: the prebuilt path never
# reads the submodules), and give the build script the pinned archive and bindings
# (build.ncl). Fail closed if upstream moves v8 or the fork rev.
here=$(cd .. && pwd)
v8_version=$MINIMAL_ARG_V8_VERSION # build.ncl's build_args
v8_rev=$MINIMAL_ARG_V8_REV
case "$(uname -m)" in
  x86_64) v8_triple=x86_64-unknown-linux-gnu ;;
  aarch64) v8_triple=aarch64-unknown-linux-gnu ;;
  *) echo "ERROR: no pinned V8 for $(uname -m)" >&2; exit 1 ;;
esac
v8_patch="v8 = { git = \"https://github.com/openai-oss-forks/rusty_v8.git\", rev = \"$v8_rev\" }"
[ "$(grep -cxF "$v8_patch" Cargo.toml)" = 1 ] || {
  echo "ERROR: Cargo.toml's v8 [patch] is not rusty_v8 @ $v8_rev; re-pin the V8 sources in build.ncl" >&2
  exit 1
}
grep -qxF "v8 = \"=$v8_version\"" Cargo.toml || {
  echo "ERROR: Cargo.toml no longer pins v8 =$v8_version; re-pin the V8 sources in build.ncl" >&2
  exit 1
}
mkdir -p "$here/rusty_v8"
tar -xof "$here/$v8_rev.tar.gz" -C "$here/rusty_v8" --strip-components=1
grep -qx "version = \"$v8_version\"" "$here/rusty_v8/Cargo.toml" || {
  echo "ERROR: the pinned rusty_v8 archive is not v8 $v8_version" >&2
  exit 1
}
sed -i "s|^v8 = { git = \"https://github.com/openai-oss-forks/rusty_v8.git\", rev = \"$v8_rev\" }\$|v8 = { path = \"$here/rusty_v8\" }|" Cargo.toml
grep -qxF "v8 = { path = \"$here/rusty_v8\" }" Cargo.toml || { echo "ERROR: v8 [patch] rewrite failed" >&2; exit 1; }
export RUSTY_V8_ARCHIVE="$here/librusty_v8_ptrcomp_sandbox_release_$v8_triple.a.gz"
export RUSTY_V8_SRC_BINDING_PATH="$here/src_binding_ptrcomp_sandbox_release_$v8_triple.rs"
# Checked again by the build script itself before it copies the archive.
export RUSTY_V8_ARCHIVE_SHA256=$(sha256sum "$RUSTY_V8_ARCHIVE" | cut -d' ' -f1)
test -f "$RUSTY_V8_SRC_BINDING_PATH"

# Upstream's release tags set the workspace version in Cargo.toml but leave the
# workspace members at 0.0.0 in the committed Cargo.lock, so `--locked` refuses it
# (rust-v0.175.0: 166 members). Let cargo sync the workspace members (and prune what
# only the dropped members used), then fail closed if any registry or git crate was
# added or its pinned version or source moved. (v8 loses its git source: it is a path
# [patch] now.)
registry_pins() {
  awk '/^\[\[package\]\]/ { n = ""; v = "" } /^name = / { n = $3 } /^version = / { v = $3 }
       /^source = / { print n, v, $3 }' Cargo.lock | sort
}
pins_before=$(registry_pins)
cargo update --workspace
added=$(comm -13 <(printf '%s\n' "$pins_before") <(registry_pins))
if [ -n "$added" ]; then
  echo "ERROR: cargo update --workspace added or moved a registry crate; only workspace members may change:" >&2
  printf '%s\n' "$added" >&2
  exit 1
fi
if grep -q 'rusty_v8' Cargo.lock; then
  echo "ERROR: Cargo.lock still takes v8 from git after the path [patch]" >&2
  exit 1
fi
[ "$(grep -A1 '^name = "v8"$' Cargo.lock | sed -n 's/^version = "\(.*\)"$/\1/p')" = "$v8_version" ] || {
  echo "ERROR: Cargo.lock's v8 is not $v8_version" >&2
  exit 1
}

# Security floor (CVE-2026-111943): upstream's own lock now carries rustls-webpki
# 0.103.16 and webpki-roots / webpki-root-certs 1.0.10, so the lock patch is gone.
# Keep failing closed if a pre-fix rustls-webpki 0.103.x or webpki-roots /
# webpki-root-certs 1.0.x ever comes back.
if grep -A1 -E '^name = "(rustls-webpki|webpki-roots|webpki-root-certs)"$' Cargo.lock |
  grep -qE '^version = "(0[.]103[.]([0-9]|1[0-5])|1[.]0[.][0-9])"$'; then
  echo "ERROR: a pre-CVE-2026-111943 rustls-webpki / webpki-roots is still in Cargo.lock" >&2
  exit 1
fi

# All network access happens here, with real entropy: crates and git deps are fetched
# (and checked against Cargo.lock) before the shim below is loaded, so no TLS session
# runs with the shim's fixed bytes.
cargo fetch --locked

# Deterministic build-time entropy (packages/detbuild, replacing the copy of the shim
# this script used to compile): interposes getrandom/getentropy so build.rs /
# proc-macro / rustc-internal HashMaps iterate in the same order every build. It wraps
# only the offline BUILD (`--frozen` refuses any network access); the produced binary
# is unaffected. The literal one-command prefix is what pkgs' detbuild-preload-guard
# requires; `detbuild` is in build_deps so the library is in the sandbox.
LD_PRELOAD=/usr/lib/minimal/libdetbuild.so cargo build --frozen --release -p codex-cli -p codex-code-mode-host

# Fail closed if a -sys crate fell back to its vendored copy.
needed=$(readelf -d target/release/codex | sed -n 's/.*(NEEDED).*\[\(.*\)\]/\1/p')
for lib in libsqlite3.so libzstd.so libonig.so libbz2.so; do
  grep -q "^$lib" <<<"$needed" ||
    { echo "ERROR: codex does not link the system $lib (NEEDED: $(echo $needed))" >&2; exit 1; }
done

# V8 brings its own libc++ (linked statically from the archive); the host must not
# need a C++ runtime from the box.
host_needed=$(readelf -d target/release/codex-code-mode-host | sed -n 's/.*(NEEDED).*\[\(.*\)\]/\1/p')
if grep -qE '^lib(std)?c\+\+' <<<"$host_needed"; then
  echo "ERROR: codex-code-mode-host links a shared C++ runtime (NEEDED: $(echo $host_needed))" >&2
  exit 1
fi

# For comparing two builds of the same spec (the reproducibility check).
echo "codex binary: $(sha256sum target/release/codex | cut -d' ' -f1) $(stat -c %s target/release/codex) bytes; NEEDED: $(echo $needed)"
echo "codex-code-mode-host binary: $(sha256sum target/release/codex-code-mode-host | cut -d' ' -f1) $(stat -c %s target/release/codex-code-mode-host) bytes; NEEDED: $(echo $host_needed)"

mkdir -p $OUTPUT_DIR/usr/bin
install -m 755 target/release/codex $OUTPUT_DIR/usr/bin/codex
# Next to codex: that is where codex looks for it (install-context).
install -m 755 target/release/codex-code-mode-host $OUTPUT_DIR/usr/bin/codex-code-mode-host

# Shell completions from the built binary (clap_complete via `codex completion <shell>`).
# HOME and CODEX_HOME point at a scratch dir so nothing reads or writes a real ~/.codex.
comp_home=$(mktemp -d)
gen_completion() {
  HOME="$comp_home" CODEX_HOME="$comp_home/.codex" ./target/release/codex completion "$1" > "$2"
  [ -s "$2" ] || { echo "ERROR: empty $1 completion" >&2; exit 1; }
}
mkdir -p "$OUTPUT_DIR/usr/share/bash-completion/completions" \
  "$OUTPUT_DIR/usr/share/zsh/site-functions" "$OUTPUT_DIR/usr/share/fish/vendor_completions.d"
gen_completion bash "$OUTPUT_DIR/usr/share/bash-completion/completions/codex"
gen_completion zsh "$OUTPUT_DIR/usr/share/zsh/site-functions/_codex"
gen_completion fish "$OUTPUT_DIR/usr/share/fish/vendor_completions.d/codex.fish"
grep -q 'complete -F _codex' "$OUTPUT_DIR/usr/share/bash-completion/completions/codex" ||
  { echo "ERROR: bash completion lacks clap's registration" >&2; exit 1; }
grep -q '^#compdef codex' "$OUTPUT_DIR/usr/share/zsh/site-functions/_codex" ||
  { echo "ERROR: zsh completion lacks #compdef codex" >&2; exit 1; }
grep -q 'complete -c codex' "$OUTPUT_DIR/usr/share/fish/vendor_completions.d/codex.fish" ||
  { echo "ERROR: fish completion lacks complete -c codex" >&2; exit 1; }
