#!/bin/sh
set -e

tar -xof "v${MINIMAL_ARG_VERSION}.tar.gz"
cd "lean4-${MINIMAL_ARG_VERSION}"

case $(uname -m) in
  x86_64)  MARCH="-march=x86-64-v3" ;;
  aarch64) MARCH="-march=armv8-a" ;;
  *)       MARCH="" ;;
esac
export CFLAGS="$MARCH -O2 -pipe -gno-record-gcc-switches -ffile-prefix-map=$(pwd)=/builddir"
export LDFLAGS="-Wl,--build-id=none"
export ARFLAGS=Drc
export CXXFLAGS="${CFLAGS}"

# `lean --githash`. Lake records it in every module's build trace, so without it the
# oleans from Mathlib's cache count as stale and are rebuilt. CMake reads it from a git
# checkout; GitHub writes the same commit into the header of the source archive.
COMMIT=$(gzip -dc "../v${MINIMAL_ARG_VERSION}.tar.gz" | git get-tar-commit-id)
[ "${#COMMIT}" -eq 40 ] || { echo "lean: no commit id in the source archive (got '$COMMIT')" >&2; exit 1; }
sed -i "/message(STATUS \"Failed to read git_sha1\")/{n;s/set(GIT_SHA1 \"\")/set(GIT_SHA1 \"$COMMIT\")/;}" src/CMakeLists.txt
grep -qF "set(GIT_SHA1 \"$COMMIT\")" src/CMakeLists.txt || { echo "lean: could not set GIT_SHA1 in src/CMakeLists.txt" >&2; exit 1; }

cmake --preset release

# Ship stage2, as upstream's releases do (lean4#15637). In stage1 the Init/Std/Lean
# .oleans are written by the vendored stage0 compiler, which can lag the source: a stage0
# with lean4#15559 (proof-only realizations not exported), which src reverts (lean4#15655),
# leaves Float.Model.UnpackedFloat.pack.eq_def out of stage1's Init, and
# Batteries/Data/Float/Lemmas.lean then fails at `extract_lets` (lean4#16755).
make -C build/release -j$(nproc) stage2

STAGE=build/release/stage2

GITHASH=$("$STAGE/bin/lean" --githash)
[ "$GITHASH" = "$COMMIT" ] || { echo "lean: --githash is '$GITHASH', expected $COMMIT" >&2; exit 1; }

mkdir -p "$OUTPUT_DIR/usr/bin"
cp "$STAGE/bin/lean" "$STAGE/bin/lake" "$STAGE/bin/leanc" "$STAGE/bin/leanchecker" "$OUTPUT_DIR/usr/bin/"
# Lake runs both by path in this directory: leanexport for `lake check` and the
# comparator commands, leanir for modules with `compiler.postponeCompile`.
cp "$STAGE/bin/leanexport" "$STAGE/bin/leanir" "$OUTPUT_DIR/usr/bin/"
# leanmake is a wrapper around make and this makefile.
cp "$STAGE/bin/leanmake" "$OUTPUT_DIR/usr/bin/"
mkdir -p "$OUTPUT_DIR/usr/share/lean"
cp "$STAGE/share/lean/lean.mk" "$OUTPUT_DIR/usr/share/lean/"

# The library sources, where upstream's releases have them (<prefix>/src/lean). Lake puts
# this directory on LEAN_SRC_PATH, which editors use to open a definition.
mkdir -p "$OUTPUT_DIR/usr/src/lean"
(cd src && find . -name '*.lean' ! -path '*/examples/*' -exec cp --parents -t "$OUTPUT_DIR/usr/src/lean" {} +)

mkdir -p "$OUTPUT_DIR/usr/share/licenses/lean"
cp LICENSE LICENSES "$OUTPUT_DIR/usr/share/licenses/lean/"

# Libraries are under lib/lean/
mkdir -p "$OUTPUT_DIR/usr/lib/lean"
cp -a "$STAGE/lib/lean/"*.a "$OUTPUT_DIR/usr/lib/lean/" 2>/dev/null || true
cp -a "$STAGE/lib/lean/"*.so* "$OUTPUT_DIR/usr/lib/lean/" 2>/dev/null || true
# The MODULE ROOTS: Init.olean, Std.olean, Lean.olean, Lake.olean sit directly
# in lib/lean/, NOT in a subdirectory, so the per-directory loop below skips
# them entirely. They are what `import Init` resolves, so without them lean
# cannot compile ANY file — not even `#eval 1+1`:
#
#   error: object file '/usr/lib/lean/Init.olean' of module Init does not exist
#
# Hard to spot because everything else looked right: 586 oleans landed under
# Init/ and Std/, and the root-level .a/.so came across in the two copies
# above. The only missing class was the one file per module that makes all the
# rest reachable.
# `*.olean*`, not `*.olean`: since Lean 4.2x each module is THREE files —
# `X.olean`, `X.olean.server`, `X.olean.private` — and lean refuses to load a
# module whose sidecars are missing ("failed to open file
# '/usr/lib/lean/Init.olean.server'"). `.ilean` is the language-server index;
# small, and what makes `lean --server` usable. pkgs#605 shipped the roots'
# `.olean` and lean STILL compiled nothing — this is the other half.
cp -a "$STAGE/lib/lean/"*.olean* "$OUTPUT_DIR/usr/lib/lean/" 2>/dev/null || true
cp -a "$STAGE/lib/lean/"*.ilean "$OUTPUT_DIR/usr/lib/lean/" 2>/dev/null || true
# `.ir` / `.ir.sig`: the compiled IR of each module, a separate file since
# Lean 4.2x. `lean` elaborates and `#eval`s without them, so a compile test
# passes — but `lake` COMPILES the definitions in a lakefile and fails its
# "compiler IR check" on the first private `Init` declaration they touch:
#   failed to compile definition, compiler IR check failed at `config…`:
#   depends on declaration '_private.Init.Data.Array.Basic…'
# so without these no Lake project can even be configured. (Found building
# aeneas-latest; the reference toolchain ships 2,483 of them.)
cp -a "$STAGE/lib/lean/"*.ir "$STAGE/lib/lean/"*.ir.sig "$OUTPUT_DIR/usr/lib/lean/" 2>/dev/null || true

# Then ASSERT they arrived. The copy above swallows errors (the `|| true` is
# there so a layout change upstream doesn't hard-fail the copy), and a glob
# happily matches the remaining files if one is absent — which is precisely how
# this package shipped a lean that could not compile anything, for however long
# it has been broken, with a green build the whole time. Turn a silent
# incomplete publish into a loud build failure. (CR on #605.)
for m in Init Std Lean Lake; do
  if [ ! -f "$OUTPUT_DIR/usr/lib/lean/$m.olean" ]; then
    echo "lean: module root $m.olean is MISSING from the install tree." >&2
    echo "  Without it, 'import $m' cannot resolve and lean compiles nothing." >&2
    echo "  Check whether upstream moved lib/lean/*.olean in this release." >&2
    exit 1
  fi
  # The sidecars are load-bearing too; a root whose .olean.server is absent
  # fails `import` exactly like a missing .olean (Lean >= 4.2x layout).
  if [ ! -f "$OUTPUT_DIR/usr/lib/lean/$m.ir" ]; then
    echo "lean: $m.ir is MISSING — lake needs each module's compiled IR to configure any project." >&2
    exit 1
  fi
  if [ ! -f "$OUTPUT_DIR/usr/lib/lean/$m.olean.server" ]; then
    echo "lean: $m.olean.server is MISSING — Lean splits modules into .olean/.olean.server/.olean.private; lean cannot load $m without all three." >&2
    exit 1
  fi
done

# Copy olean files and other lean lib data
for d in "$STAGE/lib/lean/"*/; do
  [ -d "$d" ] && cp -r "$d" "$OUTPUT_DIR/usr/lib/lean/"
done

# The stage0/src mismatch above shows up as this realized lemma missing from the exported
# olean (upstream's release has it). Checked while the module exists at this path.
PACK_LEMMAS="$OUTPUT_DIR/usr/lib/lean/Init/Data/Float/Model/Unpacked/Pack/Lemmas.olean"
if [ -f "$PACK_LEMMAS" ] && ! grep -q 'fun_cases_unfolding' "$PACK_LEMMAS"; then
  echo "lean: $PACK_LEMMAS does not export pack's fun_cases_unfolding/eq_def; Init was built by a stale stage0 (lean4#16755)." >&2
  exit 1
fi

if [ -d "$STAGE/include" ]; then
  mkdir -p "$OUTPUT_DIR/usr/include"
  cp -r "$STAGE/include/"* "$OUTPUT_DIR/usr/include/"
fi
