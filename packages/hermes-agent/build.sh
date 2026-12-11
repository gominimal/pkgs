#!/bin/sh
set -eu

PREFIX=/usr/libexec/hermes-agent

# The upstream licence forbids reusing its Google OAuth client id. This tree
# carries none; fail the build if one appears.
if grep -rIl --exclude-dir=tests 'apps\.googleusercontent\.com' . | grep -q .; then
  echo "hermes-agent: a Google OAuth client id is present in the source" >&2
  exit 1
fi

# Core dependency closure from uv.lock: pinned, hashed, wheels only.
uv export --frozen --no-dev --no-emit-project --format requirements-txt -o requirements.lock
pip3 install --root "$OUTPUT_DIR" --prefix "$PREFIX" --require-hashes --no-deps \
  --only-binary :all: -r requirements.lock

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
    tests|tests-js|website|apps|ui-tui|web|docker|nix|evals|node_modules|.git|requirements.lock|build.sh) continue ;;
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

SITE="$(ls -d "$OUTPUT_DIR$PREFIX"/lib/python3.*/site-packages)"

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
mkdir -p "$OUTPUT_DIR/usr/bin"
SITE_RUNTIME="${SITE#"$OUTPUT_DIR"}"
cat > "$OUTPUT_DIR/usr/bin/hermes" <<WRAP
#!/bin/sh
PYTHONPATH="$PREFIX/src:$SITE_RUNTIME\${PYTHONPATH:+:\$PYTHONPATH}" exec python3 -c 'import sys; from hermes_cli.main import main; sys.argv[0] = "hermes"; sys.exit(main())' "\$@"
WRAP
chmod 755 "$OUTPUT_DIR/usr/bin/hermes"

# Drop pip's own console scripts: they are not part of the outputs.
rm -rf "$OUTPUT_DIR$PREFIX/bin"

# Deterministic bytecode: replace pip's timestamped pycs with checked-hash ones.
find "$OUTPUT_DIR$PREFIX" -name '*.pyc' -delete
find "$OUTPUT_DIR$PREFIX" -name __pycache__ -type d -empty -delete
python3 -m compileall -q -j 0 --invalidation-mode checked-hash -s "$OUTPUT_DIR" -p / "$SITE" "$SRC"
