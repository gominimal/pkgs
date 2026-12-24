#!/bin/sh
# Copy jdk-25-full as it is, without lib/src.zip (see build.ncl).
set -eu

src=/usr/lib/jvm
dst="$OUTPUT_DIR/usr/lib/jvm"
[ -f "$src/lib/src.zip" ] || { echo "ERROR: jdk-25-full has no lib/src.zip" >&2; exit 1; }

mkdir -p "$dst" "$OUTPUT_DIR/usr/bin"
cp -RP --preserve=mode,timestamps "$src/." "$dst/"
chmod u+w "$dst/lib"
rm "$dst/lib/src.zip"

# The links jdk-25-full makes: every JDK tool on PATH.
for path in "$dst"/bin/*; do
  bin=${path##*/}
  ln -s "../lib/jvm/bin/$bin" "$OUTPUT_DIR/usr/bin/$bin"
done
[ -x "$OUTPUT_DIR/usr/bin/java" ] && [ -x "$OUTPUT_DIR/usr/bin/javac" ]
