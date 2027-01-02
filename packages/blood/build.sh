#!/bin/sh
set -eux

# The seed: upstream's release binary of the version this source names. Nothing
# from it is installed.
case $(uname -m) in
  x86_64)  arch=linux-x86_64; cpu=x86-64-v3 ;;
  aarch64) arch=linux-arm64;  cpu=generic ;;
  *) echo "blood: no seed for $(uname -m)" >&2; exit 1 ;;
esac
seed_tar="$PWD/blood-$MINIMAL_ARG_SEED_VERSION-$arch.tar.gz"
seed_sha=$(sha256sum "$seed_tar" | cut -d' ' -f1)
if ! grep -qF "\"tag\": \"v$MINIMAL_ARG_SEED_VERSION\"" .github/release/seed.json ||
   ! grep -qF "\"$arch\": \"$seed_sha\"" .github/release/seed.json; then
  echo "blood: the pinned seed is not the one v$MINIMAL_ARG_VERSION names:" >&2
  cat .github/release/seed.json >&2
  exit 1
fi

# A fixed path, outside the source: blood keys its objects on the folder name.
work=/tmp/blood-build
mkdir "$work"
mkdir "$work/seed" "$work/home" "$work/tmp" "$work/bin"
tar -xof "$seed_tar" -C "$work/seed"
seed=$(find "$work/seed" -type f -name blood | head -n 1)
test -x "$seed"

# Only the compiler, std and the packages they use, as upstream's release does.
sh tools/stage-bootstrap-ws.sh "$work/src" "$PWD"

# The settings of tools/build-linux-compiler-release.sh, without its old-glibc sysroot.
export HOME="$work/home" TMPDIR="$work/tmp"
export BLOOD_OFFLINE=1 BLOOD_CALLS=off BLOOD_STD_STORE=0 BLOOD_OBJ_CACHE=0
export BLOOD_CC=/usr/bin/clang BLOOD_DIRECT_LD=0 BLOOD_CPU="$cpu" BLOOD_JOBS=4

# build_stage <compiler> <name>: every stage builds at the same paths, so that
# two stages can be compared byte for byte.
build_stage() {
  ( cd "$work/src" && "$1" --db "$work/db" build blood.drive.main -o "$work/bin/blood" )
  strip "$work/bin/blood"
  mv "$work/bin/blood" "$work/$2"
  mv "$work/db" "$work/db-$2"
}
build_stage "$seed" stage1
build_stage "$work/stage1" stage2
build_stage "$work/stage2" stage3

# Stage 2 is the first compiler built by this source's own code generator. If it
# does not reproduce itself, the output depends on something besides the source.
if ! cmp "$work/stage2" "$work/stage3"; then
  sha256sum "$work/stage1" "$work/stage2" "$work/stage3" >&2
  echo "blood: stage 2 and stage 3 differ" >&2
  exit 1
fi

# blood finds std-store beside its own binary. The store is sealed against that
# exact file, so the binary must not change after this.
lib="$OUTPUT_DIR/usr/libexec/blood"
mkdir -p "$lib" "$OUTPUT_DIR/usr/bin" "$OUTPUT_DIR/usr/share/licenses/blood"
install -m 755 "$work/stage2" "$lib/blood"
( cd "$work/src" && "$lib/blood" --db "$work/db" build --std-store "$lib/std-store" )
test -s "$lib/std-store/sysroot.k2"
ln -s ../libexec/blood/blood "$OUTPUT_DIR/usr/bin/blood"

install -m 644 LICENSE THIRD-PARTY-NOTICES.md UNICODE-LICENSE.txt \
  "$OUTPUT_DIR/usr/share/licenses/blood/"
