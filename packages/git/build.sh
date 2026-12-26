#!/bin/sh
set -e

# python-bootstrap, not python: a python, openssl or sqlite bump must not rebuild this.
export PATH="/usr/lib/python-bootstrap/bin:$PATH"

case $(uname -m) in
  x86_64)  MARCH="-march=x86-64-v3" ;;
  aarch64) MARCH="-march=armv8-a" ;;
  *)       MARCH="" ;;
esac
export CFLAGS="$MARCH -O2 -pipe -gno-record-gcc-switches -ffile-prefix-map=$(pwd)=/builddir"
export LDFLAGS="-Wl,--build-id=none"
export CXXFLAGS="${CFLAGS}"
# git 2.55+ builds a Rust component (libgitcore.a) via cargo; remap paths so the
# static lib is reproducible (matches the C -ffile-prefix-map above).
export RUSTFLAGS="-C linker=gcc --remap-path-prefix=$(pwd)=/builddir --remap-path-prefix=$HOME/.cargo=/cargo"

./configure --prefix=/usr                   \
            --with-gitconfig=/etc/gitconfig \
            --with-python=python3           \
            --with-libpcre2

make -j$(nproc)
# Link libexec/git-core/{git,scalar,git-shell,...} to usr/bin instead of
# installing a second copy of each.
make DESTDIR=$OUTPUT_DIR INSTALL_SYMLINKS=1 install
[ -L "$OUTPUT_DIR/usr/libexec/git-core/git" ] && [ -x "$OUTPUT_DIR/usr/libexec/git-core/git" ] || {
  echo "ERROR: git-core/git is not a link to usr/bin/git" >&2
  exit 1
}

# Remove some ancillary tools that ship with git by default, but depend on random packages like perl
rm "${OUTPUT_DIR}/usr/bin/gitk"
rm "${OUTPUT_DIR}/usr/bin/git-cvsserver"
# git-core/git-cvsserver is a link to the one just removed.
rm "${OUTPUT_DIR}/usr/libexec/git-core/git-cvsserver"

broken=$(find -L "${OUTPUT_DIR}/usr/libexec/git-core" -type l)
[ -z "$broken" ] || {
  echo "ERROR: broken links in git-core: $broken" >&2
  exit 1
}

find -L "${OUTPUT_DIR}/usr/bin" -xtype f -executable | xargs strip --strip-debug || true
find -L "${OUTPUT_DIR}/usr/libexec/git-core" -xtype f -executable | xargs strip --strip-debug || true
