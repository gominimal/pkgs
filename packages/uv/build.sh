#!/bin/sh
set -ex

tar -xof uv-${MINIMAL_ARG_VERSION}.tar.gz
cd uv-${MINIMAL_ARG_VERSION}

export CC=gcc
export LD=gcc
export RUSTFLAGS="-C linker=gcc"

# >>> pkgmgr lock-patch (generated; regenerate with `pkgmgr lock-patch uv`, never edit)
# security-floors-lock.patch is a cargo-resolved delta against upstream's Cargo.lock; it is
# only valid for the exact lock it was generated from.
echo "c075958292055287bed2132754e122d290b5b45861d46de53cd9232d9e2d0448  Cargo.lock" | sha256sum -c --status - || {
  echo "ERROR: upstream Cargo.lock changed; run: pkgmgr lock-patch uv" >&2
  exit 1
}
patch -Np1 -i ../security-floors-lock.patch
# Security floors (version-agnostic): no locked version below a fixed release.
if grep -A1 '^name = "ctutils"$' Cargo.lock | grep -qE '^version = "0[.]4[.](([0-3])([-+][^"]*)?|4-[^"]*)"$'; then
  echo "ERROR: ctutils below its security floor 0.4.4 is in Cargo.lock (RUSTSEC-2026-0385)" >&2
  exit 1
fi
if grep -A1 '^name = "event-listener"$' Cargo.lock | grep -qE '^version = "5[.]4[.](([0-1])([-+][^"]*)?|2-[^"]*)"$'; then
  echo "ERROR: event-listener below its security floor 5.4.2 is in Cargo.lock (RUSTSEC-2026-0221)" >&2
  exit 1
fi
if grep -A1 '^name = "memmap2"$' Cargo.lock | grep -qE '^version = "0[.]9[.](([0-9]|10)([-+][^"]*)?|11-[^"]*)"$'; then
  echo "ERROR: memmap2 below its security floor 0.9.11 is in Cargo.lock (RUSTSEC-2026-0186)" >&2
  exit 1
fi
if grep -A1 '^name = "quinn-proto"$' Cargo.lock | grep -qE '^version = "0[.]11[.](([0-9]|1[0-8])([-+][^"]*)?|19-[^"]*)"$'; then
  echo "ERROR: quinn-proto below its security floor 0.11.19 is in Cargo.lock (RUSTSEC-2026-0523, RUSTSEC-2026-0524)" >&2
  exit 1
fi
if grep -A1 '^name = "quinn-udp"$' Cargo.lock | grep -qE '^version = "0[.]5[.](([0-9]|1[0-5])([-+][^"]*)?|16-[^"]*)"$'; then
  echo "ERROR: quinn-udp below its security floor 0.5.16 is in Cargo.lock (RUSTSEC-2026-0538)" >&2
  exit 1
fi
if grep -A1 '^name = "serde_json"$' Cargo.lock | grep -qE '^version = "1[.]0[.](([0-9]|[1-9][0-9]|1[0-4][0-9]|15[0-6])([-+][^"]*)?|157-[^"]*)"$'; then
  echo "ERROR: serde_json below its security floor 1.0.157 is in Cargo.lock (RUSTSEC-2026-0649, RUSTSEC-2026-0650, RUSTSEC-2026-0659)" >&2
  exit 1
fi
if grep -A1 '^name = "url"$' Cargo.lock | grep -qE '^version = "2[.]5[.](([0-8])([-+][^"]*)?|9-[^"]*)"$'; then
  echo "ERROR: url below its security floor 2.5.9 is in Cargo.lock (RUSTSEC-2026-0592)" >&2
  exit 1
fi
if grep -A1 '^name = "zstd"$' Cargo.lock | grep -qE '^version = "0[.]13[.](([0-3])([-+][^"]*)?|4-[^"]*)"$'; then
  echo "ERROR: zstd below its security floor 0.13.4 is in Cargo.lock (RUSTSEC-2026-0391)" >&2
  exit 1
fi
if grep -A1 '^name = "zstd"$' Cargo.lock | grep -qE '^version = "0[.]14[.](([0-2])([-+][^"]*)?|3-[^"]*)"$'; then
  echo "ERROR: zstd below its security floor 0.14.3 is in Cargo.lock (RUSTSEC-2026-0391)" >&2
  exit 1
fi
if grep -A1 '^name = "zstd-safe"$' Cargo.lock | grep -qE '^version = "(7[.]4[.]0-[^"]*|7[.]2[.][0-9]+([-+][^"]*)?)"$'; then
  echo "ERROR: zstd-safe below its security floor 7.4.0 is in Cargo.lock (RUSTSEC-2026-0395, RUSTSEC-2026-0396, RUSTSEC-2026-0397, RUSTSEC-2026-0398, RUSTSEC-2026-0399, RUSTSEC-2026-0400, RUSTSEC-2026-0401, RUSTSEC-2026-0402, RUSTSEC-2026-0403, RUSTSEC-2026-0404, RUSTSEC-2026-0405, RUSTSEC-2026-0406)" >&2
  exit 1
fi
if grep -A1 '^name = "zstd-safe"$' Cargo.lock | grep -qE '^version = "(8[.]2[.]0-[^"]*|8[.]0[.][0-9]+([-+][^"]*)?)"$'; then
  echo "ERROR: zstd-safe below its security floor 8.2.0 is in Cargo.lock (RUSTSEC-2026-0395, RUSTSEC-2026-0396, RUSTSEC-2026-0397, RUSTSEC-2026-0398, RUSTSEC-2026-0399, RUSTSEC-2026-0400, RUSTSEC-2026-0401, RUSTSEC-2026-0402, RUSTSEC-2026-0403, RUSTSEC-2026-0404, RUSTSEC-2026-0405, RUSTSEC-2026-0406)" >&2
  exit 1
fi
if grep -A1 '^name = "zstd-sys"$' Cargo.lock | grep -qE '^version = "2[.]1[.](([0-1])([-+][^"]*)?|2-[^"]*)"$'; then
  echo "ERROR: zstd-sys below its security floor 2.1.2 is in Cargo.lock (RUSTSEC-2026-0410)" >&2
  exit 1
fi
# <<< pkgmgr lock-patch

# Security floor (data/security_floors.toml): kept by pkgmgr when the lock
# patch it guarded became unnecessary. No pre-fix version may be locked.
if grep -A1 -E '^name = "(rustls-webpki|webpki-roots|webpki-root-certs)"$' Cargo.lock |
  grep -qE '^version = "(0[.]103[.]([0-9]|1[0-5])|1[.]0[.][0-9])"$'; then
  echo "ERROR: a pre-CVE-2026-111943 rustls-webpki / webpki-roots is still in Cargo.lock" >&2
  exit 1
fi

# Link pkgs' libzstd instead of the copy vendored in zstd-sys, so a fix to
# pkgs' zstd reaches uv through the one shared library (the same as codex).
# zstd-sys's build script panics when pkg-config cannot find libzstd, and the
# NEEDED check after the build fails closed if it ever links a bundled copy.
export ZSTD_SYS_USE_PKG_CONFIG=1
# Refuse a libzstd older than the zstd that the locked zstd-sys vendors (the
# `+zstd.X.Y.Z` suffix of its version): its bindings are for that release, and
# linking an older library would be a downgrade. The floor is read from the
# lock, so it follows each lock-patch regeneration. zstd 1.6.0 is a floor on its
# own: it fixes CVE-2026-124851 (uninitialized memory in streaming
# decompression).
vendored=$({ grep -A1 '^name = "zstd-sys"$' Cargo.lock || true; } | sed -n 's/^version = "[^"+]*+zstd[.]\([0-9.]*\)"$/\1/p')
if [ -z "$vendored" ]; then
  echo "ERROR: no zstd-sys \"+zstd.X.Y.Z\" version in Cargo.lock to take the libzstd floor from" >&2
  exit 1
fi
for floor in 1.6.0 $vendored; do
  if ! pkg-config --atleast-version="$floor" libzstd; then
    echo "ERROR: libzstd $(pkg-config --modversion libzstd) is older than $floor (zstd-sys vendors $vendored; 1.6.0 fixes CVE-2026-124851)" >&2
    exit 1
  fi
done

cargo build --locked --release

needed=$(readelf -d target/release/uv | sed -n 's/.*(NEEDED).*\[\(.*\)\]/\1/p')
if ! printf '%s\n' "$needed" | grep -q '^libzstd[.]so[.]1$'; then
  echo "ERROR: uv does not link the system libzstd.so.1 (NEEDED: $(echo $needed))" >&2
  exit 1
fi

mkdir -p $OUTPUT_DIR/usr/bin
cp target/release/uv $OUTPUT_DIR/usr/bin/uv
# uvx (crates/uv/src/bin/uvx.rs) is built by the same workspace build; it
# runs `uv tool run` through the uv binary next to it.
cp target/release/uvx $OUTPUT_DIR/usr/bin/uvx

# System-level uv.toml: trust the system CA store (/etc/ssl/certs) instead of
# the Mozilla roots compiled into uv, so a fix to ca-certificates reaches uv
# without a rebuild (CVE-2026-111943, eMudhra). uv reads /etc/uv/uv.toml as
# its lowest-precedence config (below the user's ~/.config/uv/uv.toml and the
# project's uv.toml). To opt out: --no-system-certs, `system-certs = false` in
# a user or project uv.toml, or UV_NO_SYSTEM_CONFIG=1. UV_SYSTEM_CERTS=false
# does NOT opt out: uv only lets that variable turn the setting on.
# `system-certs` is uv's name since 0.11 (`native-tls` is the deprecated one).
# With it set, uv hands certificate checks to rustls-platform-verifier, which
# on Linux trusts only the system store (/etc/ssl/certs); needs.internet brings
# ca-certificates into every environment uv lands in.
mkdir -p "$OUTPUT_DIR/etc/uv"
cat > "$OUTPUT_DIR/etc/uv/uv.toml" <<'TOML'
# Shipped by Minimal's uv package. Trust the system CA store, so CA
# removals in ca-certificates apply without rebuilding uv.
system-certs = true
TOML
