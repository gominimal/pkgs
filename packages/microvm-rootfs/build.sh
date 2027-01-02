#!/bin/bash
# Assemble a libkrun microVM guest userland as a read-only ext4 image.
#
# Everything in the image comes from the pinned upstream Alpine artifacts
# build.ncl fetches into this directory: the minirootfs tarball (musl libc +
# busybox + baselayout) unpacked as the base, overlaid with the sha256-pinned
# closure of .apk files for the tools busybox does not cover. This build no
# longer snapshots the sandbox root, so none of this repo's packages — and no
# glibc — reach the image.
#
# The image is packed with mke2fs from the e2fsprogs *build* dep (on PATH) and
# loaded as a virtio-blk block device (/dev/vda); the guest minimald ships as
# the initramfs pid-1, mounts this image and chroots into it, so the image
# itself carries no init and no minimald. e2fsprogs (mkfs.ext4) and fstrim ship
# in the image so the guest can format and reclaim the per-VM writable volume
# (/dev/vdb) mounted at /var/lib/minimal.
set -euo pipefail

STAGE="$(pwd)/stage"
rm -rf "$STAGE"
mkdir -p "$STAGE"

# Base userland. The minirootfs tarball is a complete rootfs with no top-level
# directory, so it unpacks straight into the staging root. Its own paths carry
# the modes the image needs (/tmp 1777, /root 0700).
shopt -s nullglob
minirootfs=(alpine-minirootfs-*.tar.gz)
if [ "${#minirootfs[@]}" -ne 1 ]; then
  echo "ERROR: expected exactly 1 minirootfs tarball, found ${#minirootfs[@]}: ${minirootfs[*]}" >&2
  exit 1
fi
tar -xzf "${minirootfs[0]}" -C "$STAGE"

# Overlay the pinned .apk closure. An .apk is a gzipped tar, so it is unpacked
# with tar rather than apk — the guest root is read-only and nothing in the
# closure has an install script to run (the busybox applet symlinks that do need
# one are already applied in the minirootfs; ca-certificates-bundle, which the
# closure overrides, is a single pre-generated file with no script). Unpack via a
# scratch dir so apk's own metadata entries — dotfiles at the archive root
# (.PKGINFO, .SIGN.*, .pre-/.post-install, .trigger) — can be dropped before
# the payload is merged into the staging tree.
#
# The merge goes through tar rather than cp so that a destination entry is
# replaced rather than written through: several of these packages ship a real
# binary where the minirootfs has a busybox applet symlink (/sbin/ip and
# /sbin/fstrim point at /bin/busybox), and copying onto the symlink would
# follow it and overwrite busybox itself.
#
# --warning=no-unknown-keyword: apk records per-file checksums in a pax header
# keyword tar does not know, and would otherwise warn about once per file.
apks=(*.apk)
if [ "${#apks[@]}" -eq 0 ]; then
  echo "ERROR: no .apk sources in $(pwd)" >&2
  exit 1
fi
SCRATCH="$(pwd)/apk-payload"
OVERLAID="$(pwd)/overlaid.txt"
: > "$OVERLAID"
for a in "${apks[@]}"; do
  rm -rf "$SCRATCH"
  mkdir -p "$SCRATCH"
  tar --warning=no-unknown-keyword -xzf "$a" -C "$SCRATCH"
  # Record name and version from the package's OWN metadata, before the
  # dotfiles are pruned. Parsing the filename would not do: both a package name
  # and an Alpine version contain hyphens ("libcom_err-1.47.4-r0",
  # "ncurses-terminfo-base-6.6_p20260516-r0"), so the split point is ambiguous
  # from the filename alone but explicit in .PKGINFO.
  #
  # FAIL CLOSED PER PACKAGE, not in aggregate. Skipping one unreadable .PKGINFO
  # and checking only that the manifest ended up non-empty would let any other
  # package satisfy the check while the skipped one bypassed reconciliation
  # entirely — and if THAT one is an override, the db keeps its old version and
  # the image misreports itself. "Some of the series applied" is the failure,
  # so every package must yield a name and a version.
  [ -f "$SCRATCH/.PKGINFO" ] || {
    echo "ERROR: $a has no .PKGINFO — cannot tell what it installs" >&2
    exit 1
  }
  meta="$(awk -F' = ' '
    $1 == "pkgname" { n = $2 }
    $1 == "pkgver"  { v = $2 }
    END { if (n != "" && v != "") print n " " v }
  ' "$SCRATCH/.PKGINFO")"
  [ -n "$meta" ] || {
    echo "ERROR: $a has a .PKGINFO without both pkgname and pkgver" >&2
    exit 1
  }
  printf '%s\n' "$meta" >> "$OVERLAID"
  find "$SCRATCH" -mindepth 1 -maxdepth 1 -name '.*' -exec rm -rf {} +
  tar -cf - -C "$SCRATCH" . | tar -xof - -C "$STAGE"
done
rm -rf "$SCRATCH"

# Reconcile the apk database with what the overlay actually installed.
#
# Most of the closure ADDS packages the base layer never had; those stay
# unrecorded, which is the long-standing behaviour (the minirootfs db lists 16
# packages, the image ships ~49). But a security override REPLACES a package
# the base layer does record — openssl is the first — and that leaves the
# database contradicting the filesystem: patched libraries on disk, the old
# vulnerable version still written in `installed`. Anything reading the db then
# reports CVEs that are no longer present, indefinitely, and nothing
# distinguishes that from a real finding.
#
# So rewrite `V:` for any overlaid package the base layer also recorded. The
# stanza's per-file checksums stay the base layer's and are now stale; that is
# acceptable here because the root mounts read-only and apk never runs a
# verification pass inside the guest, whereas a stale `V:` actively misreports
# the image's security state. The version is the field with consequences.
DB="$STAGE/lib/apk/db/installed"
# One manifest line per .apk, exactly. The loop above already fails on any
# package it could not read, so a short manifest means something subtler went
# wrong (a duplicate name collapsing, a write that did not land) — and the
# consequence is the same either way: an override that is never reconciled, in
# an image that builds clean and misreports itself.
manifest_lines="$(wc -l < "$OVERLAID" | tr -d ' ')"
if [ "$manifest_lines" -ne "${#apks[@]}" ]; then
  echo "ERROR: read metadata for $manifest_lines of ${#apks[@]} .apk sources — refusing to reconcile a partial set" >&2
  exit 1
fi
# -s, not -f: an EMPTY installed file passes -f, and then the rewrite emits an
# empty database, every overlay reads back as an unrecorded addition, and the
# verification loop below waves the build through. The stated contract is
# missing-or-empty, so test for it.
if [ ! -s "$DB" ]; then
  echo "ERROR: apk database at lib/apk/db/installed is missing or empty — the minirootfs layout changed" >&2
  exit 1
fi
# EXPIRY CHECK for the base-layer overrides in build.ncl. Each line names a
# package the minirootfs records and the version its override was written to
# replace. A "DROP THIS once alpine_release reaches ..." comment cannot fail a
# build; this can. When alpine_release moves, any base package that changed
# version stops the build here, so the override is re-decided instead of
# silently pinning the image BELOW a newer base layer (the reconcile below
# would rewrite V: to the older overlay version and pass). Fix by dropping the
# override if the new base is at or above it, otherwise update its line here.
OVERRIDE_BASE=(
  "zlib 1.3.2-r1"
  "libcrypto3 3.5.9-r0"
  "libssl3 3.5.9-r0"
  "busybox 1.37.0-r31"
  "busybox-binsh 1.37.0-r31"
  "ssl_client 1.37.0-r31"
  "musl 1.2.6-r3"
  "musl-utils 1.2.6-r3"
)
base_version() {
  awk -v p="$1" '$0 == "P:" p { found = 1; next } found && /^V:/ { print substr($0, 3); exit }' "$DB"
}
for entry in "${OVERRIDE_BASE[@]}"; do
  read -r name want <<<"$entry"
  have="$(base_version "$name")"
  [ "$have" = "$want" ] || {
    echo "ERROR: the base layer records $name ${have:-(absent)}, but its override in build.ncl was written against $want — drop the override if the base is now at or above it, else update OVERRIDE_BASE" >&2
    exit 1
  }
done
# And the reverse: an overlay that replaces a base-layer package needs a line
# above, so a new override cannot skip the check.
while read -r name _; do
  [ -n "$name" ] && [ -n "$(base_version "$name")" ] || continue
  printf '%s\n' "${OVERRIDE_BASE[@]}" | awk -v n="$name" '$1 == n { f = 1 } END { exit !f }' || {
    echo "ERROR: the overlay replaces base-layer package $name, which has no OVERRIDE_BASE line" >&2
    exit 1
  }
done < "$OVERLAID"

awk -v pairfile="$OVERLAID" '
  BEGIN {
    while ((getline line < pairfile) > 0) {
      split(line, f, " ")
      if (f[1] != "") want[f[1]] = f[2]
    }
  }
  /^P:/ { cur = substr($0, 3) }
  /^V:/ && (cur in want) { print "V:" want[cur]; next }
  { print }
' "$DB" > "$DB.new"
mv "$DB.new" "$DB"

# FAIL CLOSED. A rewrite that silently does not land would ship an image
# claiming a version it does not have — the same failure mode as a patch series
# that applies short. Check every overlaid package the db records and refuse to
# build an image that misdescribes itself.
while read -r name ver; do
  [ -n "$name" ] || continue
  recorded="$(awk -v p="$name" '
    $0 == "P:" p { found = 1; next }
    found && /^V:/ { print substr($0, 3); exit }
  ' "$DB")"
  # Empty means the base layer never recorded it: an addition, not an override,
  # and nothing to reconcile.
  [ -n "$recorded" ] || continue
  [ "$recorded" = "$ver" ] || {
    echo "ERROR: apk db records $name $recorded but the overlay installed $ver" >&2
    exit 1
  }
  echo "reconciled apk db: $name -> $ver (superseded the base layer)"
done < "$OVERLAID"
rm -f "$OVERLAID"

# zlib renames its real file between versions (libz.so.1.3.2 -> libz.so.1.4),
# and the overlay only adds and replaces paths, so the base layer's old
# libz.so.1.3.2 would stay on disk: unreferenced, but exactly the binary the
# override exists to remove, and a file-level scanner would report its CVEs
# against this image. Keep only the file libz.so.1 points at, and move the
# zlib stanza's file entry with it.
if [ -L "$STAGE/usr/lib/libz.so.1" ]; then
  live="$(readlink "$STAGE/usr/lib/libz.so.1")"
  [ -f "$STAGE/usr/lib/$live" ] || {
    echo "ERROR: usr/lib/libz.so.1 points at $live, which is not in the staged rootfs" >&2
    exit 1
  }
  for f in "$STAGE"/usr/lib/libz.so.1.*; do
    old="$(basename "$f")"
    [ "$old" != "$live" ] || continue
    rm -f "$f"
    awk -v old="R:$old" -v new="R:$live" '
      /^P:/ { cur = substr($0, 3) }
      cur == "zlib" && $0 == old { print new; next }
      { print }
    ' "$DB" > "$DB.new"
    mv "$DB.new" "$DB"
    echo "removed orphaned usr/lib/$old (libz.so.1 -> $live)"
  done
fi

# CA trust store: refuse to ship a bundle that still trusts a distrusted root.
# "emSign ECC Root CA - G3" (SHA-256 86A1ECBA089C4A8D3BBE2734C612BA341D813E04
# 3CF9E8A862CD5C57A36BBE6B) was distrusted by Mozilla after eMudhra's
# intermediate key compromise (CVE-2026-111943, Mozilla bug 2083449). The
# minirootfs base layer still carries it; build.ncl overlays a fixed
# ca-certificates-bundle. The needle is a line of the root's base64 PEM body
# (its public key), so it matches the PEM regardless of the comment headers
# around it. If the override is dropped while the base layer is still old, or
# an override carries an old bundle, this fails instead of shipping the root.
CA_BUNDLE="$STAGE/etc/ssl/certs/ca-certificates.crt"
[ -s "$CA_BUNDLE" ] || {
  echo "ERROR: no CA bundle at /etc/ssl/certs/ca-certificates.crt in the staged rootfs" >&2
  exit 1
}
if grep -q 'djAQBgcqhkjOPQIBBgUrgQQAIgNiAAQjpQy4LRL1KPOxst3iAhKAnjlfSU2fySU0' "$CA_BUNDLE"; then
  echo "ERROR: the staged CA bundle still trusts emSign ECC Root CA - G3 (CVE-2026-111943)" >&2
  exit 1
fi

# Per-VM writable volume mountpoint. The guest minimald mounts /dev/vdb here on
# first boot (after formatting it with mkfs.ext4). The root image is mounted
# read-only, so this directory cannot be created at runtime — it must ship in
# the image or the mount fails with ENOENT/EROFS.
mkdir -p "$STAGE/var/lib/minimal"

# Resolver mountpoint. The guest minimald points DNS at the switch's server by
# writing /run/resolv.conf and bind-mounting it over /etc/resolv.conf. A bind
# only changes the mount tree, so it works on this read-only root — but only if
# the target path already exists. The Alpine minirootfs ships no resolv.conf
# (the old sandbox-snapshot image inherited one from the build root), so without
# this the mount fails with ENOENT, the guest has no resolver at all, and
# anything that resolves a name — the in-guest `pkgs` clone during session mint
# — dies with "Could not resolve host". Empty on purpose: the contents are
# written at runtime, this only reserves the path.
: > "$STAGE/etc/resolv.conf"

# bash's loadable builtins (~2.7 MB) are only reachable via `enable -f`, which
# nothing in the guest uses. This is the one payload the .apk closure ships that
# the guest does not need: Alpine splits headers, static libs, man pages and
# docs into -dev/-doc subpackages that are not in the closure at all, so there
# is nothing else to prune.
rm -rf "$STAGE/usr/lib/bash"

# Assert the guest tools landed where the boot contract expects them, so a
# silently-empty .apk or an upstream path move fails here rather than at guest
# boot. One entry per root package in build.ncl, plus busybox from the
# minirootfs; the musl loader is checked separately below.
for f in \
  bin/busybox \
  bin/bash \
  bin/sh \
  usr/bin/git \
  sbin/ip \
  sbin/mkfs.ext4 \
  sbin/fstrim \
  usr/bin/nsenter \
  usr/sbin/nft; do
  # -L as well as -e: /bin/sh is an absolute symlink to /bin/busybox, which
  # only resolves once the image is the root.
  [ -e "$STAGE/$f" ] || [ -L "$STAGE/$f" ] || {
    echo "ERROR: expected /$f in the staged rootfs" >&2
    exit 1
  }
done
# musl's loader is the only interpreter in the image; if it is missing, or a
# glibc loader appears, the image is not what this package claims to build.
compgen -G "$STAGE/lib/ld-musl-*.so.1" >/dev/null || {
  echo "ERROR: no musl loader in the staged rootfs" >&2
  exit 1
}
if [ -e "$STAGE/lib64" ] || compgen -G "$STAGE/lib/ld-linux*" >/dev/null; then
  echo "ERROR: glibc loader in the staged rootfs — a glibc dep leaked in" >&2
  exit 1
fi

# Fail loudly (not silently with an empty output) if the image tool is absent.
command -v mke2fs >/dev/null || {
  echo "ERROR: mke2fs not found on PATH ($PATH) — is e2fsprogs in build_deps?" >&2
  exit 1
}

# Pack the staging tree into a raw ext4 image (mke2fs -d copies the tree).
# Size = tree + 10% + 8 MiB headroom, in 1 KiB blocks. The headroom must cover
# ext4 metadata (inode tables) that `du` does not account for, or `mke2fs -d`
# can fail to fit the tree.
OUT="$OUTPUT_DIR/usr/share/microvm-rootfs"
mkdir -p "$OUT"
KB="$(du -sk "$STAGE" | cut -f1)"
BLOCKS=$(( KB + KB / 10 + 8192 ))
# No journal (`-O ^has_journal`): the root mounts read-only, so the journal is
# pure overhead and its ~4 MiB+ reservation can overflow a tight image.
#
# Reproducibility: mke2fs otherwise randomizes the filesystem UUID and the
# directory hash seed and stamps the current time on every inode. Pin all three
# (fixed UUID + hash seed; SOURCE_DATE_EPOCH for inode/superblock times) so the
# image is byte-identical across builds.
export SOURCE_DATE_EPOCH="${SOURCE_DATE_EPOCH:-0}"
ROOTFS_UUID=00112233-4455-6677-8899-aabbccddeeff
mke2fs -q -t ext4 -O ^has_journal \
  -U "$ROOTFS_UUID" -E hash_seed="$ROOTFS_UUID" \
  -d "$STAGE" -b 1024 -F "$OUT/rootfs.img" "$BLOCKS"

# Assert the output exists so a silent mke2fs failure surfaces here rather than
# downstream as a missing materialize output.
[ -s "$OUT/rootfs.img" ] || {
  echo "ERROR: mke2fs did not produce $OUT/rootfs.img" >&2
  ls -la "$OUT" >&2 || true
  exit 1
}
echo "built rootfs.img: $(wc -c < "$OUT/rootfs.img") bytes (staged tree ${KB} KiB)"
