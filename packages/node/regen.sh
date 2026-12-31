# Sourced by the build.sh of node and node-lts, in the directory with the Sources: the steps
# that regenerate node's bundled JavaScript and are the same for both.
# The wasm pins and the amaro steps differ, so each build.sh has its own.
TOP=$(pwd)
NODE1=/usr/bin/node # node-26.12.1
ESBUILD_VERSION="${MINIMAL_ARG_ESBUILD:?build.ncl forwards esbuild}"
NODE1_VERSION="${MINIMAL_ARG_NODE1:?build.ncl forwards node1}"
test "$("$NODE1" --version)" = "v${NODE1_VERSION}" || { echo "/usr/bin/node is not v${NODE1_VERSION} (node-26.12.1)" >&2; exit 1; }
test "$(esbuild --version)" = "$ESBUILD_VERSION" || { echo "esbuild is not $ESBUILD_VERSION" >&2; exit 1; }
REGEN="$TOP/regen"
mkdir -p "$REGEN"
BI="$REGEN/BUILDINFO"

# report <label> <reference> <regenerated>: whether the two are identical, printed and recorded in
# BUILDINFO; a difference is a measurement, not a failure
report() {
  a=$(sha256sum < "$2" | cut -d' ' -f1)
  b=$(sha256sum < "$3" | cut -d' ' -f1)
  if [ "$a" = "$b" ]; then r=identical; else r=differs; fi
  echo "@@REGEN $r $1: reference=$a regenerated=$b"
  printf '%s: %s (reference %s, regenerated %s)\n' "$1" "$r" "$a" "$b" >> "$BI"
  if [ "$r" = differs ]; then diff -u "$2" "$3" | cut -c1-200 | head -n 80 || true; fi
}

# undici_bundle <output>: undici's build:node script, in its source tree as update-undici.sh runs
# it (esbuild, then scripts/strip-comments.js, a utf8-to-latin1 transcode, on a node)
U=deps/undici/src
undici_bundle() {
  grep -qF '"build:node": "esbuild index-fetch.js --bundle --platform=node --outfile=undici-fetch.js --define:esbuildDetection=1 --keep-names && node scripts/strip-comments.js"' "$U/package.json" ||
    { echo "undici's build:node script changed" >&2; exit 1; }
  (cd "$U" &&
    esbuild index-fetch.js --bundle --platform=node --outfile=undici-fetch.js --define:esbuildDetection=1 --keep-names &&
    "$NODE1" scripts/strip-comments.js)
  mv "$U/undici-fetch.js" "$1"
}

# minimatch_bundle <output>: minimatch's node-build script, outside the node tree as
# update-minimatch.sh runs it (node's tsconfig.json would apply otherwise), over the
# brace-expansion and balanced-match from deps/npm. npm's copy may be newer than the one
# minimatch's lockfile pins: a newer release of the same major version is used and recorded in
# BUILDINFO; an older one, or a different major version (its API may differ from what minimatch
# calls), fails
M=deps/minimatch
minimatch_bundle() {
  grep -qF '"node-build": "esbuild ./dist/commonjs/index.js --bundle --platform=node --outfile=index.js"' "$M/package.json" ||
    { echo "minimatch's node-build script changed" >&2; exit 1; }
  MW="$TOP/minimatch"
  mkdir -p "$MW/node_modules"
  cp -R "$M/package.json" "$M/dist" "$MW/"
  for p in brace-expansion balanced-match; do cp -R "deps/npm/node_modules/$p" "$MW/node_modules/"; done
  python3 - "$M/package-lock.json" "$MW/node_modules" "$BI" <<'EOF'
import json, sys
lock = json.load(open(sys.argv[1]))["packages"]
def key(v):
    return tuple(int(x) for x in v.split("."))
for p in ("brace-expansion", "balanced-match"):
    want = lock["node_modules/" + p]["version"]
    got = json.load(open(f"{sys.argv[2]}/{p}/package.json"))["version"]
    if key(got)[0] != key(want)[0]:
        sys.exit(f"minimatch's lockfile pins {p} {want}, deps/npm has {got}, a different major version")
    if key(got) < key(want):
        sys.exit(f"minimatch's lockfile pins {p} {want}, deps/npm has the older {got}")
    if got != want:
        print(f"minimatch: {p} {got} from deps/npm, newer than the lockfile's {want}")
        with open(sys.argv[3], "a") as bi:
            bi.write(f"minimatch bundles {p} {got} (deps/npm), lockfile pins {want}\n")
EOF
  (cd "$MW" && esbuild ./dist/commonjs/index.js --bundle --platform=node --outfile=index.js)
  mv "$MW/index.js" "$1"
}
