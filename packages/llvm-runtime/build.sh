#!/bin/sh
# Repack llvm's shared libraries and clang's builtin headers into a package of
# their own. A `subsetOf llvm [...]` runtime dep downloads all of llvm: the
# cache holds whole builds, and a subset is cut out of one locally. The files
# are copied as they are from the llvm build dep, so a closure that holds both
# llvm and llvm-runtime has the same bytes at the same paths.
set -eu

src=/usr/lib
dst="$OUTPUT_DIR/usr/lib"
mkdir -p "$dst"

# copy <glob>: copy every match (files and symlinks, as they are) and fail when
# llvm has none, so a library llvm stops shipping is an error, not an empty
# output.
copy() {
  found=0
  for f in "$src"/$1; do
    [ -e "$f" ] || [ -L "$f" ] || continue
    cp -P "$f" "$dst/"
    found=1
  done
  [ "$found" -eq 1 ] || { echo "ERROR: llvm build dep has no $src/$1" >&2; exit 1; }
}

copy 'libLLVM*.so*'
copy 'libclang.so*'
copy 'libclang-cpp.so*'

# Each library must resolve inside the output: a link to a file that was not
# copied would dangle for every consumer.
for so in "$dst"/*.so*; do
  [ -e "$so" ] || { echo "ERROR: $so is a dangling link" >&2; ls -l "$dst" >&2; exit 1; }
done
for so in libLLVM.so libclang.so libclang-cpp.so; do
  [ -e "$dst/$so" ] || { echo "ERROR: $so missing from llvm-runtime" >&2; exit 1; }
done

# One resource directory: two would mean two LLVMs in this build root.
set -- "$src"/clang/*/include
[ "$#" -eq 1 ] && [ -d "$1" ] || { echo "ERROR: expected one clang resource dir, got: $*" >&2; exit 1; }
major=${1#"$src"/clang/}
major=${major%/include}
mkdir -p "$dst/clang/$major"
cp -RP "$1" "$dst/clang/$major/"
[ -f "$dst/clang/$major/include/stddef.h" ] || { echo "ERROR: clang's stddef.h missing" >&2; exit 1; }
