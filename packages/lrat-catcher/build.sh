#!/bin/sh
# Build the LRATCatcher library with lake (it has no Lake dependencies, so
# nothing is fetched) for the lean we ship, and install its oleans with a
# LEAN_PATH file a consumer reads.
set -eu
export HOME="$(pwd)/home"; mkdir -p "$HOME"

# The lean we ship must be of the minor release (X.Y) upstream's lean-toolchain
# names. Upstream names X.Y.0; a Lean patch release of that minor is accepted too.
want="$(lean --version | sed -n 's/^Lean (version \([0-9]*\.[0-9]*\)\.[0-9]*,.*/\1/p')"
have="$(sed -n 's|^leanprover/lean4:v\([0-9]*\.[0-9]*\)\.[0-9]*$|\1|p' lean-toolchain)"
if [ -z "$want" ] || [ "$have" != "$want" ]; then
  echo "ERROR: lrat-catcher's lean-toolchain is '$(cat lean-toolchain)' but the lean we ship is: $(lean --version)" >&2
  echo "       The minor releases (X.Y) must match, and neither may be a release candidate." >&2
  echo "       Move `commit` in packages/lrat-catcher/build.ncl to a release whose lean-toolchain names our minor." >&2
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
# The .so files are precompileModules' per-module shared libraries: lake loads
# them for its own build, but a plain `lean` (how this package is used) never
# does, so they are not shipped.
find "$OUT" \( -name '*.trace' -o -name '*.hash' -o -name '*.log.json' -o -name '*.so' \) -delete
printf '/usr/lib/lean/lrat-catcher/lib\n' > "$OUTPUT_DIR/usr/share/lrat-catcher/LEAN_PATH"
test -f "$OUT/LRATCatcher.olean"
# Fail closed on an incomplete install: every module has its .olean and .ilean.
# Its sources have no `module` header, so lake writes no .olean.server /
# .olean.private sidecars; a module that has one of them must have both.
n=0
for f in $(cd "$OUT" && find . -name '*.olean' | sed 's|^\./||'); do
  m="$OUT/${f%.olean}"
  test -f "$m.ilean" || { echo "lrat-catcher: missing $m.ilean" >&2; exit 1; }
  if [ -f "$m.olean.server" ] || [ -f "$m.olean.private" ]; then
    test -f "$m.olean.server" && test -f "$m.olean.private" ||
      { echo "lrat-catcher: $m has one .olean sidecar without the other" >&2; exit 1; }
  fi
  n=$((n + 1))
done
echo "installed $n modules:"
(cd "$OUT" && find . -type f | sed 's|.*/[^.]*||' | sort | uniq -c)
