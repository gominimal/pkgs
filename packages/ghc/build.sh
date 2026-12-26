#!/bin/bash
set -euo pipefail

# Extract source
tar -xof "ghc-${MINIMAL_ARG_VERSION}-src.tar.xz"
cd "ghc-${MINIMAL_ARG_VERSION}"

# Patch hp2ps/Utilities.c for GCC 15 / C23 compatibility
sed -i 's/extern void\* malloc();/extern void\* malloc(long unsigned int);/' utils/hp2ps/Utilities.c
sed -i 's/extern void \*realloc();/extern void \*realloc(void \*, long unsigned int);/' utils/hp2ps/Utilities.c

# Reproducibility: GHC iterates package/UnitId collections in hash-set order,
# making the linker arg / DT_NEEDED / .dynstr order in every binary AND the
# ghc-pkg package.cache non-deterministic. Code (.text/.rodata) is already
# byte-identical; this is pure ORDERING. Sort the two collections.
#
# (1) Link order — backport of upstream GHC #26838 / MR !15453 (merged for
#     10.0.1; NOT in 9.10.x; Debian ships this exact patch for 9.10.3). Restores
#     the sorted-by-UnitId order GHC <= 9.6 had.
ghc_state=compiler/GHC/Unit/State.hs
grep -q 'import Data.List ( intersperse, partition, sortBy, isSuffixOf, sortOn )' "$ghc_state" \
  && grep -q 'let preload1 = nonDetKeysUniqMap (filterUniqMap (isJust . uv_explicit) vis_map)' "$ghc_state" \
  || { echo "ERROR: GHC link-order patch targets not found in $ghc_state — GHC source changed; revisit the #26838 backport." >&2; exit 1; }
sed -i 's/import Data.List ( intersperse, partition, sortBy, isSuffixOf, sortOn )/import Data.List ( intersperse, partition, sortBy, isSuffixOf, sortOn, sort )/' "$ghc_state"
sed -i 's/let preload1 = nonDetKeysUniqMap (filterUniqMap (isJust . uv_explicit) vis_map)/let preload1 = sort $ nonDetKeysUniqMap (filterUniqMap (isJust . uv_explicit) vis_map)/' "$ghc_state"

# (2) ghc-pkg package.cache — sort the .conf list before it is read + serialized
#     so the post-build `ghc-pkg recache` emits a byte-identical cache regardless
#     of filesystem readdir order. (No upstream fix exists; `sort` already
#     imported in Main.hs.)
ghc_pkg_main=utils/ghc-pkg/Main.hs
grep -q 'confs = map (path </>) $ filter (".conf" `isSuffixOf`) fs' "$ghc_pkg_main" \
  || { echo "ERROR: ghc-pkg package.cache patch target not found in $ghc_pkg_main — GHC source changed." >&2; exit 1; }
# The `sort $` below needs `sort` in scope; 9.10.3's Main.hs imports it (line 78),
# but guard it so a future GHC import reorg fails here, not deep in the build.
grep -qE 'import Data.List \(.*\bsort\b' "$ghc_pkg_main" \
  || { echo "ERROR: 'sort' not imported in $ghc_pkg_main — patch (2) requires it (add a sort import)." >&2; exit 1; }
sed -i 's#confs = map (path </>) $ filter (".conf" `isSuffixOf`) fs#confs = map (path </>) $ sort $ filter (".conf" `isSuffixOf`) fs#' "$ghc_pkg_main"

# Create stubs for tools ./configure / bootstrap.py checks for but aren't strictly needed
STUB_DIR="$PWD/../stub-bin"
mkdir -p "$STUB_DIR"

# Cabal stub - ./configure just checks it exists via AC_PATH_PROG(CABAL,cabal)
cat << 'EOF' > "$STUB_DIR/cabal"
#!/bin/sh
exit 0
EOF
chmod +x "$STUB_DIR/cabal"

# Sphinx stub - skip actual doc generation
cat << 'EOF' > "$STUB_DIR/sphinx-build"
#!/bin/sh
if [ "$1" = "--version" ]; then
  echo "sphinx-build 4.0.0"
  exit 0
fi
exit 0
EOF
chmod +x "$STUB_DIR/sphinx-build"

# Ensure stubs and build-produced tools are in PATH
export PATH="$STUB_DIR:$PWD/_build/bin:$PATH"

# Boot compiler: ghc-9.6.7 (the gen-13 prebuilt), always. No fallback to a ghc on PATH: that would silently build
# from whatever host GHC happened to be there and break the source-only chain.
if [ -x /usr/lib/ghc-9.6.7/bin/ghc ]; then
  BOOT=/usr/lib/ghc-9.6.7/bin/ghc; BOOT_PKG=/usr/lib/ghc-9.6.7/bin/ghc-pkg
else
  echo "ERROR: boot compiler /usr/lib/ghc-9.6.7/bin/ghc is missing (ghc-9.6.7 is a build dep)" >&2
  exit 1
fi
echo "boot compiler: ${BOOT} ($("${BOOT}" --numeric-version))"

# Bootstrap Hadrian from the offline sources tarball (9.6.4's plan, for the 9.6.7 boot).
# Its plan-bootstrap.json pins the versions of the packages bundled
# with the boot it was generated for and bootstrap.py checks them against the boot's ghc-pkg
# exactly, so rewrite them to what this boot ships and repack before passing --bootstrap-sources.
HBS="$(ls ../hadrian-bootstrap-sources-*.tar.gz | head -1)"
mkdir -p ../hbs && tar -xzf "${HBS}" -C ../hbs --no-same-owner
python3 - ../hbs/plan-bootstrap.json "${BOOT_PKG}" <<'PY'
import json, subprocess, sys
plan, ghcpkg = sys.argv[1], sys.argv[2]
d = json.load(open(plan)); n = 0
for b in d.get('builtin', []):
    v = subprocess.run([ghcpkg, '--simple-output', 'field', b['package'], 'version'], capture_output=True, text=True).stdout.split()
    if v and v[-1] != b['version']:
        b['version'] = v[-1]; n += 1
json.dump(d, open(plan, 'w'), indent=1)
print(n, 'builtin versions rewritten')
PY
tar -czf ../hbs-boot.tar.gz -C ../hbs .
python3 hadrian/bootstrap/bootstrap.py -w "${BOOT}" --bootstrap-sources ../hbs-boot.tar.gz

# Add pseudostore lib dirs to LD_LIBRARY_PATH so bootstrapped tools can find their dependencies
PSEUDO_LIBS="$(find _build/pseudostore -name "*.so*" -exec dirname {} \; | sort -u | paste -sd : || true)"
if [ -n "$PSEUDO_LIBS" ]; then
  if [ -n "${LD_LIBRARY_PATH:-}" ]; then
    export LD_LIBRARY_PATH="$PSEUDO_LIBS:$LD_LIBRARY_PATH"
  else
    export LD_LIBRARY_PATH="$PSEUDO_LIBS"
  fi
fi

# Now we can configure GHC. On aarch64 lld is in the build closure (the boot links with it) but not a
# runtime dep, so the shipped settings must not pick it up. The environment form of --disable-ld-override
# also reaches the bindist's own configure, which `hadrian install` runs without our flags.
[ "$(uname -m)" = aarch64 ] && export enable_ld_override=no
./configure \
  --prefix=/usr \
  GHC="${BOOT}"

# Hadrian flags. These MUST be identical for the build and the install invocation:
# hadrian does not encode the flavour in the _build tree paths, so an install run
# with different flags silently redoes the entire build from scratch. It also
# defaults to -j1, so the jobs flag has to be on both as well.
#
# We build the `default` flavour (-O2; vanilla + dynamic ways) because
# downstream Haskell packages need the dynamic-way libraries. Passed explicitly
# rather than left implicit -- an implicit flavour is what broke this before.
# `no_profiled_libs` leaves out the profiling way: a third copy of every library
# that only `ghc -prof` links, and 44% of this package's download.
HADRIAN_FLAGS=(-j"$(nproc)" --flavour=default+no_profiled_libs --docs=none)

# Parallel hadrian intermittently dies on a stamp file it is itself writing:
#   _build/stage1/libraries/os-string/build/stamp-os-string-2.0.7-inplace_dyn:
#   withFile: resource busy (file is locked)
# (seen on amd64 in the pkgs#1351 world build; upstream GHC #24365, still open,
# no fix in any release). There is no compile or link error behind it, so we
# retry ONCE, and only for that exact message. Shake is incremental: the rerun
# loads .shake.database, skips every rule that completed and redoes only the
# ones that did not, so the outputs of completed rules are the same bytes and
# the redone rules run the same commands with the same flags. A real failure
# (any other message, or the lock error twice) still fails the build. The output
# is tee'd to a log next to _build so the check reads hadrian's own words.
run_hadrian() {
  local phase="$1"
  shift
  local attempt rc log
  for attempt in 1 2; do
    log="$PWD/hadrian-$phase.attempt$attempt.log"
    rc=0
    _build/bin/hadrian "${HADRIAN_FLAGS[@]}" "$@" 2>&1 | tee "$log" || rc=$?
    if [ "$rc" -eq 0 ]; then
      return 0
    fi
    if [ "$attempt" -eq 1 ] && grep -qF 'resource busy (file is locked)' "$log"; then
      echo "hadrian ($phase): transient stamp-file lock race; retrying once (Shake resumes)" >&2
      continue
    fi
    echo "hadrian ($phase): failed with exit $rc on attempt $attempt; not retrying" >&2
    return "$rc"
  done
}

# Reproducibility: a package's cabal_macros.h lists the tools that exist when it is
# configured, and the stage0 haddock is linked while the first stage1 packages are
# being configured. Build it first, so every configure sees it.
run_hadrian haddock0 _build/stage0/bin/haddock

# Now we can run the build!
run_hadrian build

# And install! The install target re-checks the whole build graph under the same
# -j before copying, so it can hit the same race; it goes through the same retry.
DESTDIR=$OUTPUT_DIR run_hadrian install install --prefix=/usr

prof="$(find "$OUTPUT_DIR" \( -name '*_p.a' -o -name '*.p_hi' \) | head -3)"
[ -z "$prof" ] || { echo "ERROR: no_profiled_libs still installed profiling libraries: $prof" >&2; exit 1; }

if [ "$(uname -m)" = aarch64 ]; then
  S="$(find "$OUTPUT_DIR" -type f -name settings -path '*/lib/*' | head -1)"
  if [ -n "$S" ] && grep -q 'lld' "$S"; then
    echo "ERROR: the shipped settings link with lld, which is not a runtime dep: $S" >&2
    exit 1
  fi
fi

# amd64 twin of the lld check: the boot and its C wrapper load through glibc's own loader, and nothing
# shipped may name the retired bedrock sysroot: not the settings file (C compiler and linker flags),
# and no ELF interpreter, RPATH or RUNPATH.
if [ "$(uname -m)" = x86_64 ]; then
  BR=/usr/lib/glibc-bedrock-2.42
  bad=0
  while IFS= read -r -d '' S; do
    if grep -q "$BR" "$S"; then echo "ERROR: shipped settings name the bedrock sysroot: $S" >&2; bad=1; fi
  done < <(find "$OUTPUT_DIR" -type f -name settings -path '*/lib/*' -print0)
  while IFS= read -r -d '' f; do
    if [ "$(head -c 4 "$f" | od -An -c | tr -d ' ')" = '177ELF' ] \
       && readelf -d -l "$f" 2>/dev/null | grep -E 'RPATH|RUNPATH|interpreter' | grep -q "$BR"; then
      echo "ERROR: shipped ELF references the bedrock sysroot: $f" >&2; bad=1
    fi
  done < <(find "$OUTPUT_DIR" -type f -print0)
  [ "$bad" = 0 ] || exit 1
fi

# Refresh the package database cache so downstream builds don't see stale cache warnings
GHC_PKG="$(find "$OUTPUT_DIR" -name ghc-pkg -type f | head -1)"
if [ -n "$GHC_PKG" ]; then
    "$GHC_PKG" recache
fi