#!/bin/sh
# Imported from Wolfi `sops` (3.13.2, go) by pkgmgr import-wolfi.
set -eu
export GOROOT=/usr/go

# GHSA-jgf3-f6rg-8x3h: SOPS_HC_VAULT_ALLOWLIST defaults to "none" (see
# build.ncl). -F0 so a hunk whose context moved fails the build instead of
# applying somewhere else; set -e aborts on a rejected hunk.
patch -F0 -Np1 -i "0001-hcvault-default-allowlist-none.patch"

mkdir -p "$OUTPUT_DIR/usr/bin"
go build -trimpath -ldflags "-buildid= -w -s" -o "$OUTPUT_DIR/usr/bin/sops" ./cmd/sops
