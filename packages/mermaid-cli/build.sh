#!/bin/bash
set -euo pipefail

# mermaid-cli: npm ci from the committed package.json + package-lock.json
# (gominimal/pkgs#755), the `pkgmgr import npm` flavor. `npm ci` pins the
# WHOLE tree (202 packages, puppeteer included as mermaid-cli's peer) by
# version + integrity; the `npm install -g` this replaces re-resolved it at
# build time. --ignore-scripts: the one install script in the lock is
# puppeteer's browser download, which we never want. chromium-headless-shell-bin
# (a runtime dep) is the browser. PUPPETEER_SKIP_DOWNLOAD stays as a second
# guard. Installed into a package-PRIVATE prefix, NOT the shared
# usr/lib/node_modules the node runtime owns (#370, #751).
# Guard: the committed lock must pin the build.ncl version (the updater
# regenerates it on a bump; this catches a hand-edited version drift).
grep -qF "\"@mermaid-js/mermaid-cli\": \"$MINIMAL_ARG_VERSION\"" package.json ||
  { echo "package.json does not pin @mermaid-js/mermaid-cli $MINIMAL_ARG_VERSION — regenerate the lockfile" >&2; exit 1; }
export PUPPETEER_SKIP_DOWNLOAD=true
prefix="$OUTPUT_DIR/usr/libexec/mermaid-cli"
mkdir -p "$prefix"
cp package.json package-lock.json "$prefix/"
(cd "$prefix" && npm ci --omit=dev --ignore-scripts)
test -f "$prefix/node_modules/@mermaid-js/mermaid-cli/src/cli.js" ||
  { echo "mermaid-cli: src/cli.js missing from the npm install" >&2; exit 1; }

# Puppeteer config: "shell" headless mode, which is what chrome-headless-shell
# runs (it has no new-headless or headed mode), and add --no-sandbox when root.
mkdir -p $OUTPUT_DIR/usr/share/mermaid-cli
cat > $OUTPUT_DIR/usr/share/mermaid-cli/puppeteer.json << 'CONF'
{"headless":"shell","args":["--disable-dev-shm-usage"]}
CONF
cat > $OUTPUT_DIR/usr/share/mermaid-cli/puppeteer-root.json << 'CONF'
{"headless":"shell","args":["--no-sandbox","--disable-dev-shm-usage"]}
CONF

# Install a wrapper (instead of symlinking npm's bin) that points puppeteer at
# chromium-headless-shell-bin's browser. /usr/bin/chromium-headless-shell is a
# stable wrapper that resolves to the per-arch chrome-headless-shell binary.
mkdir -p $OUTPUT_DIR/usr/bin
cat > $OUTPUT_DIR/usr/bin/mmdc << 'WRAPPER'
#!/bin/bash
export PUPPETEER_EXECUTABLE_PATH=/usr/bin/chromium-headless-shell
PUPPETEER_CONF=/usr/share/mermaid-cli/puppeteer.json
if [ "$(id -u)" = "0" ]; then
  PUPPETEER_CONF=/usr/share/mermaid-cli/puppeteer-root.json
fi
exec node /usr/libexec/mermaid-cli/node_modules/@mermaid-js/mermaid-cli/src/cli.js -p "$PUPPETEER_CONF" "$@"
WRAPPER
chmod +x $OUTPUT_DIR/usr/bin/mmdc
