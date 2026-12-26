#!/bin/bash
set -euo pipefail

tar -xof "glibc-$MINIMAL_ARG_VERSION.tar.xz"
cd "glibc-$MINIMAL_ARG_VERSION"
# The patches glibc's own build applies, in the same order; -F0 refuses fuzz.
patches=(../0*.patch)
[ -f "${patches[0]}" ] || { echo "no glibc patches found" >&2; exit 1; }
for p in "${patches[@]}"; do patch -Np1 -F0 -i "$p"; done

# Same layout as glibc's `make install`: locales as they are, charmaps gzipped.
dst="$OUTPUT_DIR/usr/share/i18n"
mkdir -p "$dst/locales" "$dst/charmaps"
install -m 0644 localedata/locales/* "$dst/locales/"
for f in localedata/charmaps/*; do
  gzip -9nc "$f" > "$dst/charmaps/${f##*/}.gz"
done
[ -f "$dst/locales/en_US" ] && [ -f "$dst/charmaps/UTF-8.gz" ]
