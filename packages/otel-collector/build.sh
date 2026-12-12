#!/bin/sh
set -ex

export GOROOT=/usr/go
export GONOSUMCHECK=*
export GONOSUMDB=*

# OBI (OpenTelemetry eBPF Instrumentation, the donated Grafana Beyla) is
# compiled INTO otelcol-contrib as of 0.157.0: the contrib manifest declares
# `go.opentelemetry.io/obi` as a component AND carries
#   replaces: go.opentelemetry.io/obi => ../../../internal/obi-src
# That directory is NOT in the upstream repo — upstream materializes it with
# scripts/prepare-obi.sh, which curls the "source-generated" tarball (it ships
# pre-generated BPF objects, so no clang/bpf2go/Docker toolchain is needed).
# We declare that same tarball as a checksummed Source in build.ncl (repo
# convention: every input pinned by sha256) and stage it here instead of
# fetching at build time. Globbed so the version lives in ONE place (build.ncl).
MANIFEST=distributions/otelcol-contrib/manifest.yaml

# The staged OBI tarball must be the go.opentelemetry.io/obi version that the
# manifest's receiver module requires, resolved the way upstream's
# prepare-obi.sh does it: read the receiver's go.mod. The receiver is versioned
# apart from OBI since 0.167.0 (receiver v0.15.3 requires obi v1.0.1). build.ncl
# pins it separately because it does not follow the package version.
OBI_RECV=$(awk '/- gomod: go\.opentelemetry\.io\/obi\/collector / {print $NF; exit}' "$MANIFEST")
[ -n "$OBI_RECV" ] || { echo "ERROR: no go.opentelemetry.io/obi/collector line in $MANIFEST" >&2; exit 1; }
OBI_RECV_MOD=$(go mod download -json "go.opentelemetry.io/obi/collector@${OBI_RECV}" | sed -n 's/^[[:space:]]*"GoMod": "\(.*\)",*$/\1/p')
[ -f "$OBI_RECV_MOD" ] || { echo "ERROR: could not download the go.mod of go.opentelemetry.io/obi/collector@${OBI_RECV}" >&2; exit 1; }
OBI_WANT=$(awk '$1 == "go.opentelemetry.io/obi" {print $2; exit} $1 == "require" && $2 == "go.opentelemetry.io/obi" {print $3; exit}' "$OBI_RECV_MOD")
[ -n "$OBI_WANT" ] || { echo "ERROR: go.opentelemetry.io/obi/collector@${OBI_RECV} requires no go.opentelemetry.io/obi" >&2; exit 1; }
echo "OBI receiver ${OBI_RECV} requires obi ${OBI_WANT}"
[ -f "obi-${OBI_WANT}-source-generated.tar.gz" ] || {
  echo "ERROR: manifest wants OBI ${OBI_WANT}; staged: $(ls obi-*-source-generated.tar.gz)." >&2
  echo "       Move obi_version + its sha256 in build.ncl to ${OBI_WANT}." >&2
  exit 1
}
mkdir -p internal/obi-src
tar -xof "obi-${OBI_WANT}-source-generated.tar.gz" -C internal/obi-src --strip-components=1

# Install the OpenTelemetry Collector Builder (ocb) at the CORE collector version
# the manifest pins (its go.opentelemetry.io/collector/* v0.x modules), not the
# package version: the releases repo can cut patch releases (0.163.2) on a core
# that stays at 0.163.0, and cmd/builder is only tagged with core. A mismatched
# builder resolves otelcol/service at its own version and fails to build, so
# derive it and require exactly one v0 core version.
BUILDER_VERSION=$(sed -n 's#^ *- gomod: go\.opentelemetry\.io/collector/[^ ]* \(v0\.[0-9][^ ]*\)$#\1#p' "$MANIFEST" | sort -u)
[ "$(printf '%s\n' "$BUILDER_VERSION" | grep -c .)" = 1 ] || {
  echo "ERROR: expected one v0 core collector version in $MANIFEST, got: $BUILDER_VERSION" >&2
  exit 1
}
go install -trimpath "go.opentelemetry.io/collector/cmd/builder@${BUILDER_VERSION}"
OCB=$(go env GOPATH)/bin/builder

# Run ocb FROM the distribution directory. The manifest's `output_path: ./_build`
# is CWD-relative, and the obi replace path (`../../../internal/obi-src`) is
# resolved from that output dir — so ocb must run where upstream runs it
# (distributions/otelcol-contrib), making _build/../../../ == the source root.
# Running at the source root put _build at <root>/_build, so ../../../ escaped
# above it and go reported:
#   reading /internal/obi-src/go.mod: no such file or directory
cd distributions/otelcol-contrib

# go 1.27 bridge: the contrib 0.159.0 manifest resolves cockroachdb/swiss (via pebble/v2) at a
# pin whose go:linkname shims are gated `!go1.27`, so it fails to compile under go 1.27
# (undefined hashFn/getRuntimeHasher/fastrand64). Pin a newer swiss whose guard reads
# `(go1.20 && !go1.28) || untested_go_version` via the manifest's own replaces list.
# Drop on the next contrib bump if the transitive pin has moved past it; the greps fail loudly.
grep -q '^replaces:' manifest.yaml
grep -q 'cockroachdb/swiss' manifest.yaml && { echo "swiss already replaced/pinned in manifest — drop this patch"; exit 1; }
sed -i '/^replaces:/a\  - github.com/cockroachdb/swiss => github.com/cockroachdb/swiss v0.0.0-20260820225851-333444432258' manifest.yaml
grep -q 'cockroachdb/swiss => ' manifest.yaml

# go 1.27 guard: the asapauth extension must stay out of the manifest. It pulls
# in github.com/SermoDigital/jose, whose crypto/none.go init() calls
# crypto.RegisterHash(crypto.Hash(0), ...); Go 1.27 rejects hash value 0
# (golang/go 5a0e0838), so with asapauth compiled in every otelcol-contrib
# invocation panics in package init. Upstream dropped it after 0.164.0
# (opentelemetry-collector-releases#1742, for contrib#51868), which replaced the
# deletion patch pkgs#1369 carried for 0.164.0.
if grep -q '^ *- gomod: .*asapauthextension' manifest.yaml; then
  echo "asapauthextension is back in the manifest: it panics under go 1.27" >&2
  exit 1
fi

$OCB --config=manifest.yaml

mkdir -p $OUTPUT_DIR/usr/bin
install -m 755 _build/otelcol-contrib $OUTPUT_DIR/usr/bin/otelcol-contrib
