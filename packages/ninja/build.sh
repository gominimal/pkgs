#!/bin/sh
set -e

# python-bootstrap, not python: a python, openssl or sqlite bump must not rebuild this.
export PATH="/usr/lib/python-bootstrap/bin:$PATH"

python3 configure.py --bootstrap --verbose

mkdir -v -p $OUTPUT_DIR/usr/bin
install -vm755 ninja $OUTPUT_DIR/usr/bin/
