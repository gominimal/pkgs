#!/bin/bash
set -euo pipefail

# The source tarball is already extracted with strip_prefix, so we're in the source root

# cabal needs a writable HOME for its config, package index, and build store.
export CABAL_DIR="$PWD/.cabal-home"
mkdir -p "$CABAL_DIR"

# Build HLS for the GHC version available in the sandbox
export GHC="$(command -v ghc)"
export CABAL="$(command -v cabal)"

# GHC's shared libraries (libHSrts, etc.) aren't on the default library search
# path. The system alex/happy (from build_deps) link against GHC's shared libs
# and need them to run. We use --with-alex/--with-happy to point cabal at the
# pre-packaged versions instead of letting cabal download and build its own
# from Hackage — those packages already ship their template files as a data
# output, so they work with any GHC version.
GHC_LIBDIR="$(ghc --print-libdir)"
export LD_LIBRARY_PATH="${GHC_LIBDIR}:${LD_LIBRARY_PATH:-}"

# Update cabal package index
cabal update

# Build HLS with the available GHC version. The cabal.project ships with
# tests:True and benchmarks:True, which makes the solver consider test/benchmark
# deps for every transitive dependency — pass --disable-tests/--disable-benchmarks
# to build only the executable.
#
# Dependencies are fetched live from Hackage. A fetch can fail for reasons that
# have nothing to do with the build: on 2026-12-04 (pkgs#1850's world rebuild)
# 82 tarballs failed, the error naming the last place tried, the
# objects-us-east-1.dream.io mirror from hackage's mirrors.json, which answers
# 403 for every package. Retry only that failure: tarballs that did download
# stay in $CABAL_DIR, so a retry fetches just the rest. A compile error is not
# retried.
attempt=1
max_attempts=3
while :; do
  set +e
  cabal build \
    --disable-tests \
    --disable-benchmarks \
    --with-compiler="$(command -v ghc)" \
    --with-alex="$(command -v alex)" \
    --with-happy="$(command -v happy)" \
    --jobs="$(nproc)" \
    -v1 \
    exe:haskell-language-server 2>&1 | tee /tmp/hls-build.log
  rc=${PIPESTATUS[0]}
  set -e
  if [ "$rc" -eq 0 ] || [ "$attempt" -ge "$max_attempts" ] \
     || ! grep -q '^Failed to download ' /tmp/hls-build.log; then
    break
  fi
  echo "retry: cabal build failed to download $(grep -c '^Failed to download ' /tmp/hls-build.log) package(s) (attempt $attempt/$max_attempts); retrying in $(( attempt * 30 ))s" >&2
  sleep $(( attempt * 30 ))
  attempt=$(( attempt + 1 ))
done
if [ "$rc" -ne 0 ]; then
    echo "===== cabal build failed (rc=$rc) — real error: ====="
    grep -iE "\.hs:[0-9]+:[0-9]+: error|error:\s*\[GHC|error:\s*\[Cabal|undefined reference|cannot find -l|panic|internal error|cannot satisfy|conflict|could not be determined|Failed to build" /tmp/hls-build.log | tail -25 \
        || echo "(no error text captured)"
    tail -25 /tmp/hls-build.log
    exit 1
fi

# Install to OUTPUT_DIR
mkdir -p "$OUTPUT_DIR"/usr/bin
mkdir -p "$OUTPUT_DIR"/usr/lib

# Find and copy the built binary from cabal's build directory
HLS_BIN=$(cabal list-bin exe:haskell-language-server)
cp "$HLS_BIN" "$OUTPUT_DIR"/usr/bin/

# Copy all shared Haskell libraries the binary depends on
for lib in $(ldd "$HLS_BIN" | grep '\.so' | awk '{print $3}'); do
  if [ -n "$lib" ] && [ -f "$lib" ]; then
    libname="${lib##*/}"
    # Only copy Haskell-specific libraries (libHS*) to avoid bundling standard system glibc/loader libraries
    if [[ "$libname" == libHS* ]]; then
      cp "$lib" "$OUTPUT_DIR"/usr/lib/
    fi
  fi
done
