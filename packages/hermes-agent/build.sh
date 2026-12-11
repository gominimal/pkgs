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
HELPERS_DIR="$(pwd)/build-helpers"
pip3 install --target "$HELPERS_DIR" --require-hashes --no-deps --only-binary :all: -r build-helpers.txt

# cffi is a build requirement of cryptography, so it installs first and is put on
# the build path.
block cffi > req-cffi.txt
pipi -r req-cffi.txt
export PYTHONPATH="$SITE:$HELPERS_DIR"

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

CACERT="$SITE/certifi/cacert.pem"
[ -s "$CACERT" ] || { echo "hermes-agent: no certifi bundle at $CACERT" >&2; exit 1; }
if grep -q 'djAQBgcqhkjOPQIBBgUrgQQAIgNiAAQjpQy4LRL1KPOxst3iAhKAnjlfSU2fySU0' "$CACERT"; then
  echo "hermes-agent: certifi trusts emSign ECC Root CA - G3 (CVE-2026-111943)" >&2
  exit 1
fi

# Trust the system CA store (/etc/ssl/certs, from ca-certificates) instead of
# certifi's bundle: Hermes resolves certifi.where() for per-provider verification,
# and a root removed from ca-certificates must stop being trusted without a
# rebuild. where() returns the system bundle when it exists and certifi's own
# cacert.pem otherwise; contents() follows where().
CORE="$SITE/certifi/core.py"
grep -q '^from \.core import contents, where$' "$SITE/certifi/__init__.py" &&
grep -q '^    def where() -> str:$' "$CORE" || {
  echo "hermes-agent: certifi's layout changed upstream; revisit the system CA default" >&2
  exit 1
}
cat >> "$CORE" <<'PYEOF'


# minimal: prefer the system CA store (see hermes-agent's build.sh).
import os as _minimal_os

_MINIMAL_SYSTEM_CA = "/etc/ssl/certs/ca-certificates.crt"
_minimal_certifi_where = where
_minimal_certifi_contents = contents


def where() -> str:
    try:
        if _minimal_os.path.getsize(_MINIMAL_SYSTEM_CA) > 0:
            return _MINIMAL_SYSTEM_CA
    except OSError:
        pass
    return _minimal_certifi_where()


def contents() -> str:
    path = where()
    if path == _MINIMAL_SYSTEM_CA:
        with open(path, encoding="utf-8") as f:
            return f.read()
    return _minimal_certifi_contents()
PYEOF
PYTHONPATH="$SITE" python3 - <<'PYEOF'
import certifi, certifi.core
certifi.core._MINIMAL_SYSTEM_CA = "/nonexistent/ca-certificates.crt"
assert certifi.where().endswith("/certifi/cacert.pem"), certifi.where()
assert "BEGIN CERTIFICATE" in certifi.contents()
PYEOF

# Entry point of [project.scripts] hermes, run against the private site-packages.
# -P keeps the current directory off sys.path, so a project directory cannot
# shadow hermes_cli or hermes_bootstrap. HERMES_DISABLE_LAZY_INSTALLS stops
# Hermes' package manager from fetching prebuilt tools and extras into
# HERMES_HOME at run time.
mkdir -p "$OUTPUT_DIR/usr/bin"
SITE_RUNTIME="${SITE#"$OUTPUT_DIR"}"
cat > "$OUTPUT_DIR/usr/bin/hermes" <<WRAP
#!/bin/sh
HERMES_DISABLE_LAZY_INSTALLS=1 PYTHONPATH="$PREFIX/src:$SITE_RUNTIME\${PYTHONPATH:+:\$PYTHONPATH}" exec python3 -P -c 'import sys; from hermes_cli.main import main; sys.argv[0] = "hermes"; sys.exit(main())' "\$@"
WRAP
chmod 755 "$OUTPUT_DIR/usr/bin/hermes"

# Drop pip's own console scripts: they are not part of the outputs.
rm -rf "$OUTPUT_DIR$PREFIX/bin"

# Deterministic bytecode: replace pip's timestamped pycs with checked-hash ones.
find "$OUTPUT_DIR$PREFIX" -name '*.pyc' -delete
find "$OUTPUT_DIR$PREFIX" -name __pycache__ -type d -empty -delete
python3 -m compileall -q -j 0 --invalidation-mode checked-hash -s "$OUTPUT_DIR" -p / "$SITE" "$SRC"
