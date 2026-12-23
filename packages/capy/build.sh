#!/bin/sh
set -eux

# The @capysc/cli source tarball is declared as a Source in build.ncl
# (extract = true, strip_prefix), so its contents are already unpacked into the
# working directory. Build it from source rather than installing the prebuilt
# npm artifact.
srcdir="$PWD"

# Dependencies come from upstream's bun.lock, integrity hashes included.
bun install --linker=hoisted --frozen-lockfile --ignore-scripts
npm run build # tsc -> dist/

# Ship exactly the files the published package has, in a package-PRIVATE prefix,
# NOT the shared usr/lib/node_modules the node runtime owns (#370, #751).
npm pack --ignore-scripts
lib="$OUTPUT_DIR/usr/libexec/capy/lib/node_modules/@capysc/cli"
mkdir -p "$lib"
tar -xzof "capysc-cli-$MINIMAL_ARG_VERSION.tgz" -C "$lib" --strip-components=1

# Runtime tree: production dependencies only, from the same lockfile.
cp "$srcdir/bun.lock" "$lib/"
(cd "$lib" && bun install --production --linker=hoisted --frozen-lockfile --ignore-scripts)
rm "$lib/bun.lock"

chmod 0755 "$lib/bin/capy"
mkdir -p "$OUTPUT_DIR/usr/bin"
ln -s ../libexec/capy/lib/node_modules/@capysc/cli/bin/capy "$OUTPUT_DIR/usr/bin/capy"
test -e "$OUTPUT_DIR/usr/bin/capy"
