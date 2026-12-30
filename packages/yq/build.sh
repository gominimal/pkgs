#!/bin/sh
set -ex

# Backported security fix; see build.ncl.
patch -Np1 -F0 -i CVE-2026-155915.patch

export GOROOT=/usr/go
export GONOSUMCHECK=*
export GONOSUMDB=*

go build -trimpath -ldflags "-buildid= -w -s -X 'github.com/mikefarah/yq/v4/cmd.Version=${MINIMAL_ARG_VERSION}'" -o yq .

mkdir -p $OUTPUT_DIR/usr/bin
install -m 755 yq $OUTPUT_DIR/usr/bin/yq
