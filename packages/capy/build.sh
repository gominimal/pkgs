#!/bin/sh
set -eux

# The @capysc/cli source tarball is declared as a Source in build.ncl
# (extract = true, strip_prefix), so its contents are already unpacked into the
# working directory. Build it from source rather than installing the prebuilt
# npm artifact.
srcdir="$PWD"

# Upstream's package.json has an override its bun.lock does not record, and
# --frozen-lockfile refuses the mismatch. It is for @yao-pkg/pkg, which packs
# upstream's standalone binary and is not used here, so drop it; any other
# unrecorded override fails the build.
node -e '
  const fs = require("fs");
  const p = JSON.parse(fs.readFileSync("package.json", "utf8"));
  if (p.overrides && !/^  "overrides"/m.test(fs.readFileSync("bun.lock", "utf8"))) {
    const other = Object.keys(p.overrides).filter((k) => !k.startsWith("@yao-pkg/"));
    if (other.length) throw new Error("bun.lock does not record the overrides for " + other);
    delete p.overrides;
    fs.writeFileSync("package.json", JSON.stringify(p, null, 2) + "\n");
  }
'

# Dependencies come from upstream's bun.lock, integrity hashes included.
bun install --linker=hoisted --frozen-lockfile --ignore-scripts
npm run build # tsc -> dist/

# Ship exactly the files the published package has, in a package-PRIVATE prefix,
# NOT the shared usr/lib/node_modules the node runtime owns (#370, #751).
# Upstream removes this bin before publishing; `npm pack` does not run that step.
npm pkg delete bin.capy-dev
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
