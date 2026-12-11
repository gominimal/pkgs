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

# Hermes itself, without dependencies so nothing outside the lock enters.
pip3 install --root "$OUTPUT_DIR" --prefix "$PREFIX" --no-deps .

SITE="$(ls -d "$OUTPUT_DIR$PREFIX"/lib/python3.*/site-packages)"

# A dependency missing from the lock would install cleanly and fail at import.
PYTHONPATH="$SITE" python3 -m pip check

CACERT="$SITE/certifi/cacert.pem"
[ -s "$CACERT" ] || { echo "hermes-agent: no certifi bundle at $CACERT" >&2; exit 1; }
if grep -q 'djAQBgcqhkjOPQIBBgUrgQQAIgNiAAQjpQy4LRL1KPOxst3iAhKAnjlfSU2fySU0' "$CACERT"; then
  echo "hermes-agent: certifi trusts emSign ECC Root CA - G3 (CVE-2026-111943)" >&2
  exit 1
fi

# Entry point of [project.scripts] hermes, run against the private site-packages.
mkdir -p "$OUTPUT_DIR/usr/bin"
SITE_RUNTIME="${SITE#"$OUTPUT_DIR"}"
cat > "$OUTPUT_DIR/usr/bin/hermes" <<WRAP
#!/bin/sh
PYTHONPATH="$SITE_RUNTIME\${PYTHONPATH:+:\$PYTHONPATH}" exec python3 -c 'import sys; from hermes_cli.main import main; sys.argv[0] = "hermes"; sys.exit(main())' "\$@"
WRAP
chmod 755 "$OUTPUT_DIR/usr/bin/hermes"

# Drop pip's own console scripts: they are not part of the outputs.
rm -rf "$OUTPUT_DIR$PREFIX/bin"

# Deterministic bytecode: replace pip's timestamped pycs with checked-hash ones.
find "$OUTPUT_DIR$PREFIX" -name '*.pyc' -delete
find "$OUTPUT_DIR$PREFIX" -name __pycache__ -type d -empty -delete
python3 -m compileall -q -j 0 --invalidation-mode checked-hash -s "$OUTPUT_DIR" -p / "$SITE"
