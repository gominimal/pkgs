#!/bin/sh
set -eu
# The Makefile's -std=c99 hides getc_unlocked (a POSIX, not ISO C, function),
# which current GCC rejects as an implicit declaration; gnu99 declares it.
# Only drat-trim is built, not the Makefile's other tools.
grep -qF 'gcc drat-trim.c -std=c99 -O2 -o drat-trim' Makefile
gcc drat-trim.c -std=gnu99 -O2 -ffile-prefix-map="$(pwd)"=/builddir -Wl,--build-id=none -o drat-trim
install -D -m 0755 drat-trim "$OUTPUT_DIR/usr/bin/drat-trim"
