#!/bin/sh
set -ex

case $(uname -m) in
  x86_64)  MARCH="-march=x86-64-v3" ;;
  aarch64) MARCH="-march=armv8-a" ;;
  *)       MARCH="" ;;
esac
# cpio 2.15 uses K&R `int xstat()` declarations; GCC's C23 default reads `()`
# as zero-args and rejects the calls. -std=gnu17 restores the older semantics.
export CFLAGS="$MARCH -O2 -pipe -std=gnu17 -gno-record-gcc-switches -ffile-prefix-map=$(pwd)=/builddir"
export LDFLAGS="-Wl,--build-id=none"
export CXXFLAGS="${CFLAGS}"

patch -Np1 -F0 -i "CVE-2026-66485.patch"
patch -Np1 -F0 -i "CVE-2026-66484.patch"
patch -Np1 -F0 -i "CVE-2026-66486.patch"

./configure --prefix=/usr
make -j"$(nproc)"
make DESTDIR="$OUTPUT_DIR" install

# Regression tests for the three patches.
cpio="$PWD/src/cpio"
mkdir -p cve-test/make/sub cve-test/extract/sub
fail() { echo "cpio: $1" >&2; exit 1; }

# CVE-2026-66484: with --no-absolute-filenames a hard link must not reach a
# file outside the extraction directory. Symlink targets stay as they are.
(
  cd cve-test/make/sub
  echo archived > ../victim
  ln ../victim hardlink
  ln -s /absolute/target symlink
  printf '../victim\nhardlink\nsymlink\n' | "$cpio" -o -H ustar > ../../links.tar
)
echo outside > cve-test/extract/victim
(cd cve-test/extract/sub && "$cpio" -i --no-absolute-filenames < ../../links.tar)
[ "$(cat cve-test/extract/sub/hardlink)" = archived ] ||
  fail "CVE-2026-66484: a hard link escaped the extraction directory"
[ "$(readlink cve-test/extract/sub/symlink)" = /absolute/target ] ||
  fail "a symlink target was rewritten"

# CVE-2026-66485: a 16 MiB member name must be an error, not a stack overflow.
{
  printf '070701%08x%08x%08x%08x%08x%08x%08x%08x%08x%08x%08x%08x%08x' \
    1 33188 1 0 0 0 0 0 0 0 0 16777219 0
  printf 'a/'
  head -c 16777212 /dev/zero | tr '\0' b
  printf '/c\0'
  head -c 512 /dev/zero
} > cve-test/longname.cpio
rc=0
(cd cve-test/extract && "$cpio" -id < ../longname.cpio > ../longname.log 2>&1) || rc=$?
[ "$rc" -gt 0 ] && [ "$rc" -lt 126 ] ||
  fail "CVE-2026-66485: a 16 MiB member name ended with status $rc"

# CVE-2026-66486: a listing must not pass a member's escape sequences through.
esc=$(printf '\033')
(
  cd cve-test/make
  : > "red$esc[31m"
  printf '%s\n' "red$esc[31m" | "$cpio" -o -H newc > ../escape.cpio
)
listing=$("$cpio" -itv < cve-test/escape.cpio)
case "$listing" in
  *"$esc"*) fail "CVE-2026-66486: the listing holds a raw escape sequence" ;;
  *'red\033[31m'*) ;;
  *) fail "unexpected listing: $listing" ;;
esac
echo "cpio: regression tests passed"
