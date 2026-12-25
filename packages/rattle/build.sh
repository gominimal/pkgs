#!/bin/bash
# rattle: bootstrap the Rattle compiler from AnTT (rattle/bootstrap.sh, six stages; stages 4 and 5 must
# match byte for byte) and install it with its standard library's source.
set -euo pipefail

case $(uname -m) in
  x86_64) ;;
  *)
    echo "rattle supports only x86-64 Linux (its backend emits x86-64 code)" >&2
    exit 1
    ;;
esac

# The Source unpacks the monorepo (antt/, rattle/, x86-model/) into the working directory.
patch -Np1 -i ./glibc.patch

cd rattle
export CC=gcc
./bootstrap.sh

install -D -m 755 build/rattle "$OUTPUT_DIR/usr/bin/rattle"

# library/ links into third_party/ (ported files); copy the files themselves.
mkdir -p "$OUTPUT_DIR/usr/share/rattle"
cp -rL library "$OUTPUT_DIR/usr/share/rattle/library"

doc="$OUTPUT_DIR/usr/share/doc/rattle"
mkdir -p "$doc/antt"
cp LICENSE NOTICE bootstrap/notices.md bootstrap/LICENSE-LIBUNWIND "$doc/"
cp ../antt/LICENSE ../antt/NOTICE.md "$doc/antt/"
