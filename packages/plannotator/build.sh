#!/bin/sh
set -ex

# Upstream's .github/workflows/release.yml compiles x64 for
# bun-linux-x64-baseline (older CPUs). We use plain bun-linux-x64 instead, so
# that on both arches the target equals our own bun's default target and
# `bun build --compile` embeds OUR bun (CompileTarget.exePath -> selfExePath).
# Any other target makes bun download @oven/bun-linux-x64-baseline from the npm
# registry at build time: upstream's runtime, unpinned, without the
# CVE-2026-111943 root-store patch carried in packages/bun. Baseline buys
# nothing here: glibc and bun are built with -march=x86-64-v3, so every
# minimal amd64 machine already has AVX2.
case "$(uname -m)" in
  x86_64)  BUN_TARGET=bun-linux-x64 ;;
  aarch64) BUN_TARGET=bun-linux-arm64 ;;
  *) echo "unsupported arch: $(uname -m)" >&2; exit 1 ;;
esac

# >>> pkgmgr npm-lock-patch (generated; regenerate with `pkgmgr lock-patch plannotator`, never edit)
# npm-security-floors.patch moves entries of upstream's bun.lock to fixed releases; it is
# only valid for the exact lock it was generated from.
echo "e48ed8c4f173a561eed9c4e310ab28340127d106d132a09bc15937eed3a807d2  bun.lock" | sha256sum -c --status - || {
  echo "ERROR: upstream bun.lock changed; run: pkgmgr lock-patch plannotator" >&2
  exit 1
}
patch -Np1 -i npm-security-floors.patch
# <<< pkgmgr npm-lock-patch

# --ignore-scripts: node-pty's install script shells out to node-gyp, which we
# do not ship, and the build dies with "node-gyp: command not found". Skipping
# it is safe for the artifact we produce. Upstream's own
# packages/server/agent-terminal-runtime.ts explains why:
#
#   "Bun cannot dlopen the native node-pty addon, so the PTY server ...
#    node-pty ships prebuilds for macOS and Windows only"
#
# i.e. node-pty is NOT linked into the `bun build --compile` output — it is
# located at run time, and upstream already handles it being absent. Building
# it here would produce an addon the compiled binary cannot load anyway.
bun install --frozen-lockfile --ignore-scripts

# The guides.show viewer pin (packages/core/guide-viewer-manifest.ts) is
# generated and gitignored, so the tarball lacks it, and since 0.28.x the hook
# server imports it: without a pin, `bun build --compile` fails with
# `Could not resolve: "@plannotator/core/guide-viewer-manifest"`. The pin names
# the viewer entry files (content hashes + SRI) that exported guides load from
# https://guides.show/v1/.
#
# Upstream's release.yml writes it with `bun run build:viewer-pin` (vite-build
# this commit's viewer, pin its manifest). We do NOT mirror that step: our
# viewer build does not reproduce upstream's entry hash (0.28.48: ours
# viewer.DDZT_-Us.js, upstream's viewer.D8SS6c3e.js; the CSS matches; we build
# with bun 1.3.14, upstream with 1.4.4), and guides.show serves only
# upstream's files, so that pin would make every exported guide reference a
# viewer that 404s.
#
# Instead run upstream's root postinstall, which --ignore-scripts skipped: it
# writes the committed FALLBACK pin (apps/guides-show/build/fallback-viewer-pin.json,
# a viewer already published on guides.show and frozen by upstream's own test),
# "so an unbuilt pin never points at a missing file". Exports then use that
# older published viewer rather than this tag's.
#
# Since 0.29.9 the same postinstall also builds packages/diagrams (tsc + asset copy) into the
# dist/ that @plannotator/diagrams exports and the hook UI imports; without it build:hook fails
# with `Failed to resolve entry for package "@plannotator/diagrams"`. Run the postinstall as
# upstream wrote it, and fail if it changes so a new step is read before it runs.
grep -qF '"postinstall": "bun apps/guides-show/build/sync-manifest.ts --if-missing && bun run --cwd packages/diagrams build",' package.json ||
  { echo "plannotator's root postinstall changed; review it before running it" >&2; exit 1; }
bun run postinstall
grep -E '^  (js|css):' packages/core/guide-viewer-manifest.ts
test -f packages/diagrams/dist/index.js

# Upstream builds the review and hook UIs before compiling; the compiled
# binary embeds their output.
bun run build:review
bun run build:hook

# __CLI_VERSION__ is injected at compile time — without it `--version` reports
# a placeholder, which is also what the smoketest would catch.
#
# Deliberately NOT mirrored: upstream's release compile also passes
# `--define __PLANNOTATOR_RELEASE__=true`. That mark only switches on the
# default-on anonymous daily ping to ping.plannotator.ai
# (packages/shared/daily-ping.ts); upstream defines every build without it as
# a dev build that never pings. A distro rebuild is not upstream's release CI,
# so we leave it off.
VERSION="${MINIMAL_ARG_VERSION}"
bun build apps/hook/server/index.ts \
  --compile \
  --no-compile-autoload-bunfig \
  --target="$BUN_TARGET" \
  --define "__CLI_VERSION__=\"$VERSION\"" \
  --outfile plannotator

# The runtime embedded in ./plannotator must be our bun: its compiled-in root
# store must not carry the emSign roots packages/bun removes (CVE-2026-111943).
# BUN_BE_BUN=1 makes a --compile output run as plain bun, so this checks the
# shipped binary itself, and fails if a target change ever makes bun fetch a
# stock runtime again.
cat > ./minimal-check-emsign-roots.js <<'JS'
const { X509Certificate, createHash } = require("node:crypto");
const { rootCertificates } = require("node:tls");
const removed = [
  "86a1ecba089c4a8d3bbe2734c612ba341d813e043cf9e8a862cd5c57a36bbe6b",
  "125609aa301da0a249b97a8239cb6a34216f44dcac9f3954b14292f2e8c8608f",
  "bc4d809b15189d78db3e1d8cf4f9726a795da1643ca5f1358e1ddb0edc0d7eb3",
];
const fps = new Set(rootCertificates.map(p => createHash("sha256").update(new X509Certificate(p).raw).digest("hex")));
const left = removed.filter(h => fps.has(h));
if (fps.size < 100 || left.length) { console.log(`roots=${fps.size} still bundled: ${left}`); process.exit(1); }
JS
BUN_BE_BUN=1 ./plannotator ./minimal-check-emsign-roots.js

install -d "$OUTPUT_DIR/usr/bin"
install -m 755 plannotator "$OUTPUT_DIR/usr/bin/plannotator"
