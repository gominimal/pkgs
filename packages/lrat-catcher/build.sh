#!/bin/sh
# Build the LRATCatcher library with lake (it has no Lake dependencies, so
# nothing is fetched) for the lean we ship, and install its oleans with a
# LEAN_PATH file a consumer reads.
set -eu
export HOME="$(pwd)/home"; mkdir -p "$HOME"

want="leanprover/lean4:v$(lean --version | sed -n 's/^Lean (version \([0-9.]*\).*/\1/p')"
have="$(cat lean-toolchain)"
if [ "$have" != "$want" ]; then
  echo "ERROR: lrat-catcher's lean-toolchain is '$have' but the lean we ship is '$want'." >&2
  exit 1
fi
grep -q '"packages": \[\]' lake-manifest.json || { echo "ERROR: lrat-catcher now has Lake dependencies" >&2; exit 1; }

# The lakefile has precompileModules = true: lake compiles each module's C to
# a shared library with $LEAN_CC (default `cc`, which the sandbox lacks).
export LEAN_CC=gcc
lake build LRATCatcher

OUT="$OUTPUT_DIR/usr/lib/lean/lrat-catcher/lib"
mkdir -p "$OUT" "$OUTPUT_DIR/usr/share/lrat-catcher"
cp -a .lake/build/lib/lean/. "$OUT/"
# Lake's per-module traces and hashes are build bookkeeping, not library.
find "$OUT" \( -name '*.trace' -o -name '*.hash' -o -name '*.log.json' \) -delete
printf '/usr/lib/lean/lrat-catcher/lib\n' > "$OUTPUT_DIR/usr/share/lrat-catcher/LEAN_PATH"
test -f "$OUT/LRATCatcher.olean"
# Fail closed on an incomplete install: every module has its .olean, the two
# sidecars lean refuses to load without, and its .ir (as aeneas-latest).
n=0
for f in $(cd "$OUT" && find . -name '*.olean' | sed 's|^\./||'); do
  m="$OUT/${f%.olean}"
  for ext in olean.server olean.private ir; do
    if [ ! -f "$m.$ext" ]; then
      echo "lrat-catcher: missing $m.$ext" >&2
      exit 1
    fi
  done
  n=$((n + 1))
done
echo "installed $n modules"
