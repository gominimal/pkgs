#!/bin/sh
set -e

tar -xof "glibc-${MINIMAL_ARG_VERSION}.tar.xz"
cd "glibc-${MINIMAL_ARG_VERSION}"

# glibc 2.44 release branch (release/2.44/master up to a19add984c, 2.44-95):
# the 2.44 CVEs fixed there plus the branch's other backported fixes, carried as
# one diff the way Debian's git-updates.diff does (see build.ncl and the
# patch header for the commit list). Applied before configure so a failed
# hunk fails the build under `set -e`; -F0 refuses fuzzy hunks so a context
# drift on a later bump fails too instead of landing elsewhere. The patch
# lives one level up because we extracted into a subdirectory above. Drop it
# on the bump to 2.45 (or rebase it onto 2.44.1 if that is ever tagged).
patch -Np1 -F0 -i "../0001-glibc-2.44-release-branch-a19add984c.patch"
# Last commit in the range adds this test; its presence proves the whole
# patch went in, not a prefix of it.
test -f iconvdata/tst-bug35016.c
# Two fixes on glibc master (2.45) that release/2.44 does not carry yet,
# applied after the branch diff, also with -F0. Drop each once the branch (or
# 2.45) carries it.
#   CVE-2026-136270, OUTPUT_CHARSET in AT_SECURE programs: master 360590d3b2
#   CVE-2026-146838, CP1255/CP1258 MB_CUR_MAX: master 622b721b23
patch -Np1 -F0 -i "../0002-CVE-2026-136270-intl-output-charset-at-secure.patch"
patch -Np1 -F0 -i "../0003-CVE-2026-146838-cp1255-cp1258-mb-cur-max.patch"
grep -q '"OUTPUT_CHARSET' sysdeps/generic/unsecvars.h
grep -q '^<mb_cur_max> 3$' localedata/charmaps/CP1255

mkdir -v build
cd build

echo "rootsbindir=/usr/sbin" > configparms

case $(uname -m) in
  x86_64)  MARCH="-march=x86-64-v3" ;;
  aarch64) MARCH="-march=armv8-a" ;;
  *)       MARCH="" ;;
esac
export CFLAGS="$MARCH -O2 -pipe -gno-record-gcc-switches -ffile-prefix-map=$(pwd)=/builddir"
export LDFLAGS="-Wl,--build-id=none"
export CXXFLAGS="${CFLAGS}"
export ARFLAGS=Drc

# glibc's configure and scripts/*.py run python3 from PATH: python-bootstrap's
# (see build.ncl), which lives under its own prefix.
export PATH="/usr/lib/python-bootstrap/bin:$PATH"
../configure --prefix=/usr                  \
            --disable-werror                \
            --disable-nscd                  \
            libc_cv_slibdir=/usr/lib        \
            --enable-stack-protector=strong \
            --enable-kernel=6.1

make -j$(nproc)
# TODO way too slow
# make check
make DESTDIR=$OUTPUT_DIR install

sed '/RTLDLIST=/s@/usr@@g' -i $OUTPUT_DIR/usr/bin/ldd

# The locale sources ship in glibc-i18n (39% of this package's download, and
# only localedef reads them), so compile from the source tree, not from
# /usr/share/i18n of the glibc in the build root.
export I18NPATH="$(cd ../localedata && pwd)"
rm -r "$OUTPUT_DIR/usr/share/i18n"

mkdir -vp $OUTPUT_DIR/usr/lib/locale
localedef --prefix=$OUTPUT_DIR -i en_US -f ISO-8859-1 en_US
localedef --prefix=$OUTPUT_DIR -i en_US -f UTF-8 en_US.UTF-8
# Sessions run with LANG=C.UTF-8. In directory form, as Debian ships it.
localedef --no-archive -i C -f UTF-8 "$OUTPUT_DIR/usr/lib/locale/C.utf8"
[ -f "$OUTPUT_DIR/usr/lib/locale/C.utf8/LC_CTYPE" ] || { echo "localedef produced no C.utf8 LC_CTYPE" >&2; exit 1; }
