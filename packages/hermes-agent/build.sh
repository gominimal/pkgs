#!/bin/sh
set -eu

PREFIX=/usr/libexec/hermes-agent

# The upstream licence forbids reusing its Google OAuth client id. This tree
# carries none; fail the build if one appears.
if grep -rIl --exclude-dir=tests 'apps\.googleusercontent\.com' . | grep -q .; then
  echo "hermes-agent: a Google OAuth client id is present in the source" >&2
  exit 1
fi

# Core dependency closure from uv.lock: pinned and hashed, no resolver. The
# optional native distributions (pillow-heif, resvg-py, nemo-relay and
# firecrawl-anydoc) are left out: Hermes imports each of them lazily and degrades
# without it.
uv export --frozen --no-dev --no-emit-project --format requirements-txt \
  --no-emit-package pillow-heif --no-emit-package resvg-py \
  --no-emit-package nemo-relay --no-emit-package firecrawl-anydoc \
  -o requirements.lock

# Every distribution that ships compiled code is built from its sdist, against
# the libraries in this build environment. All others install from their pure
# Python wheels.
NATIVE="aiohttp cffi charset-normalizer cryptography frozenlist httptools jiter markupsafe multidict pillow propcache psutil pydantic-core ruamel-yaml-clib watchfiles wcwidth yarl"
NO_BINARY="$(echo "$NATIVE" | tr ' ' ',')"

# One requirement block per distribution: the name line plus its indented
# hash and "via" lines.
block() {
  awk -v want="$1" '/^[^ #]/ { keep = ($0 ~ "^" want "==") } keep' requirements.lock
}
for name in $NATIVE; do
  [ -n "$(block "$name")" ] || { echo "hermes-agent: $name is not in the lock" >&2; exit 1; }
done

SITE="$OUTPUT_DIR$PREFIX/lib/python$(python3 -c 'import sys; print("%d.%d" % sys.version_info[:2])')/site-packages"
export CC=gcc
export LD=gcc
export RUSTFLAGS="-C linker=gcc --remap-path-prefix=$(pwd)=/builddir --remap-path-prefix=$HOME/.cargo=/cargo"
# pip unpacks and builds each sdist under TMPDIR, so keep that below the build
# directory, where the prefix map covers it.
export TMPDIR="$(pwd)/tmp"
mkdir -p "$TMPDIR"
export CFLAGS="${CFLAGS:-} -ffile-prefix-map=$(pwd)=/builddir -gno-record-gcc-switches"
export CXXFLAGS="${CXXFLAGS:-} -ffile-prefix-map=$(pwd)=/builddir -gno-record-gcc-switches"
# ARFLAGS is left unset: the cc crate passes it to ar as extra arguments, which
# breaks the cryptography build, and no static archive is installed.
export LDFLAGS="${LDFLAGS:-} -Wl,--build-id=none"
# The maturin-built sdists (pydantic-core, jiter, watchfiles, cryptography) each
# ship a Cargo.lock; build against it.
export MATURIN_PEP517_ARGS="--locked"

pipi() {
  pip3 install --root "$OUTPUT_DIR" --prefix "$PREFIX" --require-hashes --no-deps \
    --no-build-isolation --no-binary "$NO_BINARY" "$@"
}

# Pure Python build helpers some sdists import (expandvars for the aiohttp-family
# build hooks, pkgconfig, pybind11). They stay in the build directory and are
# not part of the outputs.
cat > build-helpers.txt <<'HELPERS'
expandvars==1.1.2 --hash=sha256:d1652fe4e61914f5b88ada93aaedb396446f55ae4621de45c8cb9f66e5712526
pkgconfig==1.6.0 --hash=sha256:98e71754855e9563838d952a160eb577edabb57782e49853edb5381927e6bea1
pybind11==3.1.0 --hash=sha256:b8488090f8acffbcb6b5d6a85571a6827a0a2981ffb75e5a0b27b87c4a6b7dd0
HELPERS
# pip names its build directories at random: tempfile for pip-install-*, and
# uuid4 for the per-package directory below it. Those paths end up in the
# compiled extensions (__FILE__ in cryptography's _openssl.c, for one). A
# sitecustomize on PYTHONPATH makes both count up from zero instead.
DETSITE="$(pwd)/build-detsite"
mkdir -p "$DETSITE"
cat > "$DETSITE/sitecustomize.py" <<'PYSITE'
import itertools
import tempfile
import uuid


class _Counter:
    def __init__(self):
        self._n = itertools.count()

    def __iter__(self):
        return self

    def __next__(self):
        return "%06d" % next(self._n)


tempfile._name_sequence = _Counter()

_uuids = itertools.count(1)
uuid.uuid4 = lambda: uuid.UUID(int=next(_uuids), version=4)
PYSITE
export PYTHONPATH="$DETSITE"
HELPERS_DIR="$(pwd)/build-helpers"
pip3 install --target "$HELPERS_DIR" --require-hashes --no-deps --only-binary :all: -r build-helpers.txt

# cffi is a build requirement of cryptography, so it installs first and is put on
# the build path.
block cffi > req-cffi.txt
pipi -r req-cffi.txt
export PYTHONPATH="$SITE:$HELPERS_DIR:$DETSITE"

block cryptography > req-cryptography.txt
block pillow > req-pillow.txt
awk '/^[^ #]/ { skip = ($0 ~ /^(cffi|cryptography|pillow)==/) } !skip' requirements.lock > req-rest.txt

pipi -r req-rest.txt
pipi -r req-cryptography.txt
# Fail the build when Pillow cannot find a codec library, rather than shipping a
# build that silently lacks it.
pipi -C jpeg=enable -C zlib=enable -C freetype=enable -C lcms=enable \
  -C jpeg2000=enable -C webp=enable -C xcb=enable -r req-pillow.txt

# Hermes itself runs from the source-checkout layout: its setup.py refuses wheel
# builds outside upstream's Nix build, and the modules resolve skills, locales and
# plugin manifests relative to the tree. Frontend sources and tests stay out.
SRC="$OUTPUT_DIR$PREFIX/src"
mkdir -p "$SRC"
# The build directory may contain $OUTPUT_DIR, so copy entry by entry and skip
# anything that holds it.
OUT_ABS="$(realpath "$OUTPUT_DIR")"
for entry in $(ls -A); do
  case "$entry" in
    tests|tests-js|website|apps|ui-tui|web|docker|nix|evals|node_modules|.git|requirements.lock|req-*.txt|build-helpers*|build.sh) continue ;;
  esac
  case "$OUT_ABS/" in "$(realpath "$entry")"/*) continue ;; esac
  cp -a "$entry" "$SRC/"
done

# The release identity hermes_cli.version_info reads, beside the code. Without
# a stamp or a .git directory the CLI reports its version as unknown. The commit
# is the one the release tag points at; no build time is recorded.
cat > "$SRC/install-stamp.json" <<STAMP
{
  "schemaVersion": 2,
  "commit": "$MINIMAL_ARG_COMMIT",
  "commitDate": null,
  "branch": null,
  "dirty": false,
  "source": "local",
  "distribution": null,
  "updateMechanism": "external",
  "baseVersion": "$MINIMAL_ARG_VERSION",
  "displayVersion": "$MINIMAL_ARG_VERSION",
  "distance": 0,
  "payload": "bootstrap",
  "tag": null
}
STAMP

# Nothing prebuilt: every installed distribution is a pure wheel or was built
# here, and no wheel carries its own copies of shared libraries.
if grep -l 'Tag: .*manylinux' "$SITE"/*.dist-info/WHEEL; then
  echo "hermes-agent: a prebuilt manylinux wheel was installed" >&2
  exit 1
fi
if ls -d "$SITE"/*.libs "$SITE"/*/*.libs 2>/dev/null | grep -q .; then
  echo "hermes-agent: a distribution bundles shared libraries" >&2
  exit 1
fi
python3 - <<'PYEOF'
from PIL import features
for f in ("jpg", "zlib", "freetype2", "littlecms2", "jpg_2000", "webp", "xcb"):
    assert features.check(f), f
PYEOF

# A dependency missing from the lock would install cleanly and fail at import.
# Upstream's uv.lock overrides browser-harness' exact pillow==12.3.0 pin with
# pillow 13 (pyproject.toml, tool.uv override-dependencies, for the 13.0.0
# security fixes); that one conflict is expected, any other is a failure.
CHECK="$(PYTHONPATH="$SITE" python3 -m pip check || true)"
UNEXPECTED="$(printf '%s\n' "$CHECK" | grep -v '^browser-harness 0\.1\.13 has requirement pillow==12\.3\.0, but you have pillow ' | grep -v '^$' || true)"
if [ -n "$UNEXPECTED" ]; then
  printf '%s\n' "$UNEXPECTED" >&2
  exit 1
fi

# Trust the system CA store (/etc/ssl/certs, from ca-certificates) instead of
# certifi's bundle: Hermes resolves certifi.where() for per-provider verification,
# and a root removed from ca-certificates must stop being trusted without a
# rebuild. where() and contents() always use the system bundle, and certifi's own
# cacert.pem is removed.
CORE="$SITE/certifi/core.py"
grep -q '^from \.core import contents, where$' "$SITE/certifi/__init__.py" &&
grep -q '^    def where() -> str:$' "$CORE" || {
  echo "hermes-agent: certifi's layout changed upstream; revisit the system CA default" >&2
  exit 1
}
rm -f "$SITE/certifi/cacert.pem"
cat >> "$CORE" <<'PYEOF'


# minimal: the system CA store is the only bundle (see hermes-agent's build.sh).
_MINIMAL_SYSTEM_CA = "/etc/ssl/certs/ca-certificates.crt"


def where() -> str:
    return _MINIMAL_SYSTEM_CA


def contents() -> str:
    with open(_MINIMAL_SYSTEM_CA, encoding="utf-8") as f:
        return f.read()
PYEOF
PYTHONPATH="$SITE" python3 - <<'PYEOF'
import certifi
assert certifi.where() == "/etc/ssl/certs/ca-certificates.crt", certifi.where()
PYEOF
if find "$OUTPUT_DIR$PREFIX" -name cacert.pem | grep -q .; then
  echo "hermes-agent: a certifi-style bundle is installed" >&2
  exit 1
fi

# Entry point of [project.scripts] hermes, run against the private site-packages.
# -P keeps the current directory off sys.path, so a project directory cannot
# shadow hermes_cli or hermes_bootstrap. HERMES_DISABLE_LAZY_INSTALLS stops
# Hermes' package manager from fetching prebuilt tools and extras into
# HERMES_HOME at run time.
mkdir -p "$OUTPUT_DIR/usr/bin"
SITE_RUNTIME="${SITE#"$OUTPUT_DIR"}"
cat > "$OUTPUT_DIR/usr/bin/hermes" <<WRAP
#!/bin/sh
# Keep only absolute entries of the caller's PYTHONPATH: an empty or relative
# entry would put the current directory back on sys.path.
extra=
old_ifs=\$IFS
IFS=:
for p in \${PYTHONPATH:-}; do
  case "\$p" in
    /*) extra="\$extra:\$p" ;;
  esac
done
IFS=\$old_ifs
HERMES_DISABLE_LAZY_INSTALLS=1 PYTHONPATH="$PREFIX/src:$SITE_RUNTIME\$extra" exec python3 -P -c 'import sys; from hermes_cli.main import main; sys.argv[0] = "hermes"; sys.exit(main())' "\$@"
WRAP
chmod 755 "$OUTPUT_DIR/usr/bin/hermes"

# Drop pip's own console scripts: they are not part of the outputs.
rm -rf "$OUTPUT_DIR$PREFIX/bin"

# Deterministic bytecode: replace pip's timestamped pycs with checked-hash ones.
find "$OUTPUT_DIR$PREFIX" -name '*.pyc' -delete
find "$OUTPUT_DIR$PREFIX" -name __pycache__ -type d -empty -delete
# maturin writes a CycloneDX SBOM into each wheel it builds, and its contents
# differ from build to build. Drop them and their RECORD lines.
for d in "$SITE"/*.dist-info/sboms; do
  [ -d "$d" ] || continue
  rm -rf "$d"
  sed -i '/\.dist-info\/sboms\//d' "$(dirname "$d")/RECORD"
done

# One process: a parallel compileall (-j) writes different bytes for the same
# source from run to run.
python3 -m compileall -q --invalidation-mode checked-hash -s "$OUTPUT_DIR" -p / "$SITE" "$SRC"
