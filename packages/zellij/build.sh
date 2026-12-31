#!/bin/sh
set -ex
export CC=gcc
export LD=gcc
# The remaps keep the build directory and cargo's home out of the binary.
REMAP="--remap-path-prefix=$PWD=/builddir --remap-path-prefix=$HOME/.cargo=/cargo"
export RUSTFLAGS="-C linker=gcc $REMAP"
export OPENSSL_DIR=/usr
export OPENSSL_NO_VENDOR=1

# Security floor: Cargo.lock must hold no version below the fix in its series.
#   rustls-webpki 0.103.x: >= 0.103.16 (CVE-2026-111943, RUSTSEC-2026-0382)
#   webpki-roots 1.0.x: >= 1.0.10 (CVE-2026-111943, RUSTSEC-2026-0383)
#   webpki-root-certs 1.0.x: >= 1.0.10 (CVE-2026-111943, RUSTSEC-2026-0383)
if grep -A1 -E '^name = "(rustls-webpki|webpki-roots|webpki-root-certs)"$' Cargo.lock |
  grep -qE '^version = "(0[.]103[.]([0-9]|1[0-5])|1[.]0[.][0-9])"$'; then
  echo "ERROR: a pre-CVE-2026-111943 rustls-webpki / webpki-roots is still in Cargo.lock" >&2
  exit 1
fi

# Lock floor (OpenSSL 4): Cargo.lock must hold no openssl-sys 0.9.x below 0.9.117.
if grep -A1 '^name = "openssl-sys"$' Cargo.lock | grep -qE '^version = "0[.]9[.](([0-9]|[1-9][0-9]|10[0-9]|11[0-6])([-+][^"]*)?|117-[^"]*)"$'; then
  echo "ERROR: openssl-sys below its lock floor 0.9.117 is in Cargo.lock (OpenSSL 4)" >&2
  exit 1
fi

# OpenSSL 4: curl-sys's bundled curl 8.4.0 reads OpenSSL's now-opaque
# ASN1_INTEGER and fails on 4.x, so zellij must link the system libcurl.
# Two things forced the bundled copy: the default `vendored_curl` feature
# (isahc/static-curl), dropped here, and isahc's `http2` feature, because
# curl-sys only accepts a system curl that reports HTTP2 (ours has no nghttp2).
# The patch removes `http2` (Cargo.toml + the matching Cargo.lock edit).
patch -Np1 -i ./openssl-4-no-isahc-http2.patch
grep -q 'features = \["text-decoding"\]' Cargo.toml || {
  echo "ERROR: isahc http2 removal did not apply" >&2
  exit 1
}
# CVE-2026-119375 (RUSTSEC-2026-0459): zellij-utils turns on rusqlite's
# `bundled` feature, which compiles libsqlite3-sys 0.38.2's own SQLite 3.53.2
# into the binary. Drop it so libsqlite3-sys links the system
# libsqlite3 (packages/sqlite, 3.54.1). Cargo.lock has to follow: `bundled`
# is what pulls libsqlite3-sys's optional `cc` build-dependency, and without it
# cargo drops `cc` from libsqlite3-sys's dependency list, which `--locked`
# refuses to write. `cc` itself stays in the lock (15 other crates use it), so
# that one list entry is the whole change.
sed -i 's/rusqlite = { version = "0.40", default-features = false, features = \["bundled"\]/rusqlite = { version = "0.40", default-features = false/' zellij-utils/Cargo.toml
if grep -q 'rusqlite.*bundled' zellij-utils/Cargo.toml; then
  echo "ERROR: rusqlite's bundled feature is still on (CVE-2026-119375)" >&2
  exit 1
fi
grep -q '^rusqlite = { version = "0.40", default-features = false' zellij-utils/Cargo.toml || {
  echo "ERROR: zellij-utils no longer declares rusqlite the way this edit expects" >&2
  exit 1
}
sed -i '/^name = "libsqlite3-sys"$/,/^]$/{/^ "cc",$/d}' Cargo.lock
if awk '/^name = "libsqlite3-sys"$/{f=1} f&&/^]$/{f=0} f&&/^ "cc",$/{found=1} END{exit !found}' Cargo.lock; then
  echo "ERROR: libsqlite3-sys still lists cc in Cargo.lock" >&2
  exit 1
fi
grep -A3 '^name = "libsqlite3-sys"$' Cargo.lock | grep -q '^version = "0.38.2"$' || {
  echo "ERROR: Cargo.lock no longer pins libsqlite3-sys 0.38.2, which this edit expects" >&2
  exit 1
}
# The built-in plugins. Upstream commits them as prebuilt .wasm files and embeds
# those in the binary; build them from default-plugins/ instead. Every upstream
# blob is deleted first, so a plugin this misses fails the zellij build.
#
# The rust package has no wasm32 std, so -Zbuild-std builds it from the library
# source the package ships (nightly-only, hence RUSTC_BOOTSTRAP, for this step
# only). wasi-libc supplies crt1 and libc.a; llvm's wasm-ld links. The stack
# size is the one in upstream's .cargo/config.toml.
#
# std also needs pthread keys, which wasi-libc has only since wasi-sdk-25; ours
# stays at wasi-sdk-21 for undici's llhttp. wasip1 has one thread, so a table is
# enough. Destructors never run: a plugin's thread ends with its module.
plugins="$(sed -n '/ZELLIJ_BUILTIN_PLUGIN_NAMES: &\[&str\] = &\[/,/^\];/s/^    "\(.*\)",$/\1/p' zellij-utils/src/distribution.rs)"
[ -n "$plugins" ] || { echo "ERROR: found no plugin names in distribution.rs" >&2; exit 1; }
grep -q 'zstack-size=524288' .cargo/config.toml || {
  echo "ERROR: upstream changed the plugins' stack size in .cargo/config.toml" >&2
  exit 1
}
rm zellij-utils/assets/plugins/*.wasm
cat > pthread-keys.c <<'EOF'
#define KEYS 128
#define EAGAIN 6
#define EINVAL 28
static const void *values[KEYS];
static unsigned char used[KEYS];
int pthread_key_create(unsigned *key, void (*destructor)(void *))
{
	(void)destructor;
	for (unsigned k = 0; k < KEYS; k++) {
		if (!used[k]) {
			used[k] = 1;
			values[k] = 0;
			*key = k;
			return 0;
		}
	}
	return EAGAIN;
}
int pthread_key_delete(unsigned key)
{
	if (key >= KEYS || !used[key])
		return EINVAL;
	used[key] = 0;
	return 0;
}
int pthread_setspecific(unsigned key, const void *value)
{
	if (key >= KEYS || !used[key])
		return EINVAL;
	values[key] = value;
	return 0;
}
void *pthread_getspecific(unsigned key)
{
	return key < KEYS && used[key] ? (void *)values[key] : 0;
}
EOF
clang --target=wasm32-wasip1 -mcpu=mvp -mmutable-globals -O2 -Wall -Werror -c -o pthread-keys.o pthread-keys.c
packages=
for p in $plugins; do packages="$packages -p $p"; done
env -u RUSTFLAGS RUSTC_BOOTSTRAP=1 \
  CARGO_TARGET_X86_64_UNKNOWN_LINUX_GNU_LINKER=gcc \
  CARGO_TARGET_AARCH64_UNKNOWN_LINUX_GNU_LINKER=gcc \
  CARGO_TARGET_WASM32_WASIP1_LINKER=wasm-ld \
  CARGO_TARGET_WASM32_WASIP1_RUSTFLAGS="-Clink-arg=-zstack-size=524288 -Clink-arg=$PWD/pthread-keys.o -Lnative=/usr/lib/wasi/lib/wasm32-wasip1 $REMAP" \
  cargo build --locked --release -Zbuild-std=std,panic_abort --target wasm32-wasip1 $packages
for p in $plugins; do
  install -m 644 "target/wasm32-wasip1/release/$p.wasm" zellij-utils/assets/plugins/
done
ls -l zellij-utils/assets/plugins

# Features: upstream's defaults are plugins_from_target, vendored_curl,
# web_server_capability and (since 0.46.0) terminal. We keep only
# web_server_capability:
#   - vendored_curl: off, see the OpenSSL 4 note above.
#   - terminal: off. It pulls in zellij-terminal, a desktop terminal emulator
#     (winit/glutin GUI that dlopens libX11/libEGL/libfontconfig). This package
#     stays the terminal multiplexer; a separate zellij-terminal package can
#     come later if it is wanted.
#   - plugins_from_target: dropped because it only affects DEBUG builds
#     (zellij-utils/src/distribution.rs). A release build always embeds
#     zellij-utils/assets/plugins/*.wasm, the files built above.
cargo build --locked --release --no-default-features --features web_server_capability
readelf -d target/release/zellij | grep -q 'NEEDED.*libcurl\.so' || {
  echo "ERROR: zellij does not link the system libcurl (vendored curl crept back in?)" >&2
  exit 1
}
readelf -d target/release/zellij | grep -q 'NEEDED.*libsqlite3\.so' || {
  echo "ERROR: zellij does not link the system libsqlite3 (bundled SQLite crept back in?)" >&2
  exit 1
}

mkdir -p $OUTPUT_DIR/usr/bin
install -m 755 target/release/zellij $OUTPUT_DIR/usr/bin/zellij

# Shell completions, generated by the just-built binary:
# `zellij setup --generate-completion <shell>` (zellij-utils/src/setup.rs; clap
# output plus zellij's own extras). Before parsing arguments zellij creates its
# log dir under $TMPDIR and its config/cache dirs under $HOME/XDG, so point all
# of them at a scratch dir inside the build tree.
comp_home="$(pwd)/completion-home"
mkdir -p "$comp_home/tmp"
for shell in bash zsh fish; do
  HOME="$comp_home" XDG_CONFIG_HOME="$comp_home/config" \
    XDG_CACHE_HOME="$comp_home/cache" XDG_DATA_HOME="$comp_home/data" \
    TMPDIR="$comp_home/tmp" \
    target/release/zellij setup --generate-completion "$shell" > "zellij.$shell"
  # Non-empty: a generator that errors to stdout and exits 0 still yields a file.
  [ -s "zellij.$shell" ]
done
# Each file is the shell it claims to be, and carries clap's generated part, not
# just zellij's appended extras (comp.fish alone also has `complete -c zellij`).
grep -q 'complete -F _zellij' zellij.bash
head -1 zellij.zsh | grep -qx '#compdef zellij'
grep -q '__fish_zellij_global_optspecs' zellij.fish
grep -q '^complete -c zellij' zellij.fish
install -D -m 0644 zellij.bash "$OUTPUT_DIR/usr/share/bash-completion/completions/zellij"
install -D -m 0644 zellij.zsh "$OUTPUT_DIR/usr/share/zsh/site-functions/_zellij"
install -D -m 0644 zellij.fish "$OUTPUT_DIR/usr/share/fish/vendor_completions.d/zellij.fish"

# Every built-in plugin loads: start a background session whose layout has all
# of them, and look for each one in zellij's log. The plugins are compiled when
# they load, so this also checks that zellij's interpreter accepts the modules.
t="$(pwd)/plugin-test"
mkdir -p "$t/tmp" "$t/config/layouts" "$t/run"
{
  echo 'layout {'
  for p in $plugins; do
    echo "  tab { pane; pane { plugin location=\"zellij:$p\"; }; }"
  done
  echo '}'
} > "$t/config/layouts/all.kdl"
echo 'default_layout "all"' > "$t/config/config.kdl"
plugin_env() {
  env HOME="$t" TMPDIR="$t/tmp" XDG_CACHE_HOME="$t/cache" XDG_DATA_HOME="$t/data" \
    ZELLIJ_CONFIG_DIR="$t/config" ZELLIJ_SOCKET_DIR="$t/run" SHELL=/bin/sh TERM=xterm "$@"
}
attach=0
plugin_env timeout 60 target/release/zellij attach --create-background plugins || attach=$?
missing=
log=
for i in $(seq 60); do
  [ "$attach" = 0 ] || break # no session, so nothing to wait for
  missing=
  log="$(find "$t/tmp" -name zellij.log)"
  for p in $plugins; do
    grep -qs "Loaded plugin '$p'" "$log" || missing="$missing $p"
  done
  [ -n "$missing" ] || break
  sleep 1
done
plugin_env timeout 30 target/release/zellij kill-session plugins || true
[ -n "$log" ] || log="$(find "$t/tmp" -name zellij.log)"
if [ "$attach" != 0 ] || [ -n "$missing" ] || grep -qi 'panicked' "$log"; then
  if [ -f "$log" ]; then cat "$log" >&2; else echo "zellij wrote no log" >&2; fi
  echo "ERROR: built-in plugins did not load (attach exit status $attach):$missing" >&2
  exit 1
fi
grep "Loaded plugin '" "$log"
