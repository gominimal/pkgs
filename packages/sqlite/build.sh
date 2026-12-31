#!/bin/sh
set -e

# Both names must match the archive in build.ncl. The 3.53.3 bump updated the
# `cd` but not the `tar`, so this extracted 3.50.4 and then changed into a
# directory that did not exist.
tar -xof sqlite-autoconf-3550000.tar.gz
cd sqlite-autoconf-3550000

# FTS5 fixes from sqlite trunk past 3.55.0 (CVE-2026-152923, -154739, -154740,
# -154741, -154742), rewritten against the amalgamation; see the patch header.
patch -Np1 -F0 -i ../fts5-cve-2026-12.patch

# Seven more from trunk (CVE-2026-161338, -161339, -162305, -162306, -162307,
# -162312, -162442), the same way; see the patch header.
patch -Np1 -F0 -i ../cve-2026-12-30.patch

case $(uname -m) in
  x86_64)  MARCH="-march=x86-64-v3" ;;
  aarch64) MARCH="-march=armv8-a" ;;
  *)       MARCH="" ;;
esac
export CFLAGS="-DSQLITE_ENABLE_COLUMN_METADATA $MARCH -O2 -pipe -gno-record-gcc-switches -ffile-prefix-map=$(pwd)=/builddir"
export LDFLAGS="-Wl,--build-id=none"
export ARFLAGS=Drc

./configure  --prefix=/usr         \
            --disable-static       \
            --enable-fts4          \
            --enable-fts5          \
            --enable-rtree         \
            --enable-session       \
            --soname=legacy

make -j$(nproc)

make DESTDIR="$OUTPUT_DIR" install

# sqlite's autosetup configure (3.48+) sets NO SONAME unless --soname is given
# (autosetup/sqlite-config.tcl, sqlite-handle-soname). Without one, a consumer
# that links libsqlite3.so by path records that path as DT_NEEDED: Qt 6's
# sqlite plugin NEEDed "/usr/lib/libsqlite3.so". "legacy" is the historical
# libsqlite3.so.0 every distro ships; make install already creates that link.
readelf -d "$OUTPUT_DIR"/usr/lib/libsqlite3.so."$(cat VERSION)" | grep -q 'SONAME.*\[libsqlite3\.so\.0\]' \
  || { echo "ERROR: libsqlite3 has no SONAME libsqlite3.so.0" >&2; exit 1; }
