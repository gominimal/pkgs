#!/bin/sh
set -eu

# Everything comes from the pinned Sources: --no-index keeps pip off PyPI, and
# --no-build-isolation uses the setuptools package instead of downloading one.
pip3 wheel -w dist --no-index --no-build-isolation --no-deps --no-cache-dir \
  "./diffoscope-${MINIMAL_ARG_VERSION}.tar.gz" \
  ./libarchive_c-*.tar.gz \
  ./python-magic-*.tar.gz
pip3 install --no-index --no-deps --no-user --root "$OUTPUT_DIR" dist/*.whl

# --no-deps hides a dependency added by a new release, so check the result.
SITE="$(ls -d "$OUTPUT_DIR"/usr/lib/python3.*/site-packages)"
PYTHONPATH="$SITE" python3 -m pip check

# ctypes' find_library() has neither ldconfig nor gcc inside a composed
# root, so libarchive-c cannot locate libarchive.so on its own — but it
# honors $LIBARCHIVE. Ship the console script behind a wrapper that points
# it at the library (overridable, harmless when unset elsewhere).
mv "$OUTPUT_DIR/usr/bin/diffoscope" "$OUTPUT_DIR/usr/bin/diffoscope-real"
cat > "$OUTPUT_DIR/usr/bin/diffoscope" <<'WRAP'
#!/bin/sh
export LIBARCHIVE="${LIBARCHIVE:-/usr/lib/libarchive.so.13}"
exec /usr/bin/diffoscope-real "$@"
WRAP
chmod 755 "$OUTPUT_DIR/usr/bin/diffoscope"
