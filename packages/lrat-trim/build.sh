#!/bin/sh
set -eu
grep -qF "static const char *version = \"$MINIMAL_ARG_VERSION\";" lrat-trim.c
./configure
make COMPILE="gcc -Wall -O3 -DNDEBUG -ffile-prefix-map=$(pwd)=/builddir -Wl,--build-id=none"
install -D -m 0755 lrat-trim "$OUTPUT_DIR/usr/bin/lrat-trim"
