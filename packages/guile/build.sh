#!/bin/bash
set -euo pipefail
: "${MINIMAL_ARG_VERSION:?build_args must include version}"

case $(uname -m) in
  x86_64)  MARCH="-march=x86-64-v3" ;;
  aarch64) MARCH="-march=armv8-a" ;;
  *)       MARCH="" ;;
esac
export CFLAGS="$MARCH -O2 -pipe -gno-record-gcc-switches -ffile-prefix-map=$(pwd)=/builddir"
export LDFLAGS="-Wl,--build-id=none"
export GUILE_AUTO_COMPILE=0

tar -xJof "guile-${MINIMAL_ARG_VERSION}.tar.xz"
cd "guile-${MINIMAL_ARG_VERSION}"

# The tarball ships compiled bytecode for the bootstrap modules (prebuilt/*/ice-9/*.go). Delete it so the
# build compiles them from source with the C interpreter.
find prebuilt -name '*.go' -delete
[ -z "$(find prebuilt -name '*.go')" ] || { echo "guile: prebuilt .go files remain" >&2; exit 1; }

./configure --prefix=/usr \
            --disable-static \
            --disable-error-on-warning

# Reproducibility (https://bugs.gnu.org/20272): the Scheme modules are compiled
# in three stages, and a stage0 or stage1 compile loads every module it needs
# from that stage's own .go files when they already exist, or else from the
# stage below (meta/build-env.in, GUILE_LOAD_COMPILED_PATH). Under a parallel
# make, which modules exist at that moment varies, so the compiler that stage1
# produces varies, and so does the code it compiles for stage2, the .go files
# that are installed (ice-9/psyntax-pp.go differed between builds). Compile
# stage0 and stage1 one module at a time. The C code (lib, libguile) and stage2,
# which loads only from stage1, stay parallel. The first step is what the
# top-level Makefile does before it recurses into lib/.
jobs=$(nproc)
{
  make -C libguile scmconfig.h &&
    make -j"$jobs" -C lib &&
    make -j"$jobs" -C meta &&
    make -j"$jobs" -C libguile &&
    make -j"$jobs" -C module &&
    make -j1 -C stage0 &&
    make -j1 -C stage1 &&
    make -j"$jobs"
} > make.log 2>&1 || { tail -40 make.log >&2; echo "guile: make failed" >&2; exit 1; }
# the bootstrap/ tree compiles the compiler with the interpreter before anything else is compiled
grep -q 'BOOTSTRAP' make.log || { echo "guile: no BOOTSTRAP stage in the build" >&2; exit 1; }
make DESTDIR="$OUTPUT_DIR" install
# gdb's auto-load helper lands beside the library as libguile-3.0.so.*-gdb.scm, inside the libs glob
rm -f "$OUTPUT_DIR"/usr/lib/libguile-*-gdb.scm

# installed compiler runs from the staged tree; module dirs are the major.minor effective version
GUILE_API="${MINIMAL_ARG_VERSION%.*}"
LD_LIBRARY_PATH="$OUTPUT_DIR/usr/lib" GUILE_LOAD_PATH="$OUTPUT_DIR/usr/share/guile/$GUILE_API" \
  GUILE_LOAD_COMPILED_PATH="$OUTPUT_DIR/usr/lib/guile/$GUILE_API/ccache" \
  "$OUTPUT_DIR/usr/bin/guile" -c "(exit (string=? (version) \"$MINIMAL_ARG_VERSION\"))"
