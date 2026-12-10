#!/bin/sh
# Imported from Wolfi `gnupg` (2.4.9, autotools) by pkgmgr import wolfi.
# Configure opts below were ported from the Wolfi recipe's `with.opts`.
# TODO: REVIEWER — confirm they apply to a from-source (non-apk) build.
set -eu
# Reproducibility flags (see AGENTS.md).
export CFLAGS="${CFLAGS:-} -ffile-prefix-map=$(pwd)=/builddir -gno-record-gcc-switches"
export CXXFLAGS="$CFLAGS"
export LDFLAGS="${LDFLAGS:-} -Wl,--build-id=none"
export ARFLAGS=Drc
# Wolfi patches (applied before configure). -F0: a patch whose context no
# longer matches must fail here, not land at a fuzzed offset.
patch -Np1 -F0 -i "0010-avoid-beta-warning.patch"
patch -Np1 -F0 -i "0210-dirmngr-hkp-avoid-potential-race-condition-when-some-host-die.patch"
patch -Np1 -F0 -i "fix-i18n.patch"
patch -Np1 -F0 -i "make-aes-default-for-fips.patch"
# ALWAYS regenerate, do not condition on ./configure being absent.
#
# The release tarball ships an executable `configure`, so the old
# `if [ ! -x ./configure ]` guard skipped autoreconf entirely, and a patch to
# configure.ac or autogen.sh (0010-avoid-beta-warning.patch, which configure.ac
# runs through `autogen.sh --find-version`) applied cleanly but did nothing.
# (CodeRabbit caught this on #721; it appeared when this package moved from the
# GitHub archive, which has no configure, to the release tarball, which does.)
# libassun-version.patch was dropped at 2.5.24: upstream now requires
# libassuan 3.0.0 itself.
autoreconf -fi
#: doc/Makefile.am renders the module-overview and card-
# architecture diagrams from SVG with ImageMagick's `convert`, which we do not
# package — the targets are BUILT_SOURCES, so make dies with Error 127 before
# anything else. gnupg gates the whole doc subdir behind AM_CONDITIONAL
# (BUILD_DOC), so this is upstream's own switch rather than a hack. Only the
# rendered diagrams and manual are lost; --help and the man pages that matter
# for CLI use are unaffected.
# Three fixes to what `pkgmgr import wolfi` emitted here:
#   * dropped --enable-maintainer-mode. The release tarball's file timestamps
#     make `make` think aclocal.m4 is stale, and maintainer mode then reruns
#     the autotools chain — Error 127 on aclocal.m4. Release tarballs are
#     already bootstrapped; maintainer mode is for git checkouts.
#   * --disable-nlss -> --disable-nls. The original was a typo, and configure
#     only *warns* on unrecognised flags, so NLS was never actually disabled
#     and nothing failed to tell us.
#   * removed a duplicated --prefix=/usr.
./configure --prefix=/usr --enable-deterministic-archives --disable-nls \
            --enable-bzip2 --enable-tofu --enable-scdaemon \
            --enable-ccid-driver --sbindir=/usr/bin
make MAKEINFO=true -j"$(nproc)"
make MAKEINFO=true DESTDIR="$OUTPUT_DIR" install
# Drop libtool archives — they embed absolute build-time paths.
find "$OUTPUT_DIR" -name '*.la' -delete
# The sandbox seeds $OUTPUT_DIR/usr/lib64 -> lib so lib64 installs land in
# usr/lib. Our usr/** output glob would ship that symlink (followed, it also
# duplicates every library under a real usr/lib64/). One package shipping
# usr/lib64 as a symlink and another as a directory is a path collision in any
# sandbox holding both; the order is spec-hash-dependent, and the wrong order is
# a hard "File exists" (gnupg's smoke test, pkgs#1242). Libraries live in usr/lib.
rm -f "$OUTPUT_DIR/usr/lib64"
