#!/bin/sh
# Regenerate clickhouse's source tarball (build.ncl's gs:// Source): the tag
# plus every contrib/ submodule at the commit the tag pins, one level, built
# from git objects by mktar2.py (sorted entries, mtime 0, uid/gid 0). Not run
# by the build. Run from an empty directory; V is the ClickHouse version.
#
#   sh make-source-tarball.sh 26.8.54.12-lts 26.8.54.12
#   sha256sum clickhouse-26.8.54.12-src-with-rust.tar.zst
#
# Every submodule is fetched, the Rust ones included (rust_vendor, corrosion,
# delta-kernel-rs, wasmtime, chdig): build.sh fails without them. #1849's
# recipe filtered those five out; do not follow it.
set -eu
tag="v$1"; v="$2"
here="$(cd "$(dirname "$0")" && pwd)"
git clone --depth 1 --branch "$tag" https://github.com/ClickHouse/ClickHouse.git ch
(
  cd ch
  git submodule init
  git config -f .gitmodules --get-regexp '.*path' | sed 's/[^ ]* //' |
    xargs -P 8 -I_ git submodule update --depth=1 --single-branch _
)
python3 -I "$here/mktar2.py" ch "clickhouse-$v" "clickhouse-$v-src-with-rust.tar"
zstd -19 -T8 "clickhouse-$v-src-with-rust.tar"   # zstd 1.5.x
