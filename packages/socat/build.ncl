let { standaloneTest, Attrs, BuildSpec, Local, OutputBin, OutputData, Source, Test, .. } = import "minimal.ncl" in

let base-build = import "../base-build/build.ncl" in
let coreutils = import "../coreutils/build.ncl" in
let glibc = import "../glibc/build.ncl" in
let make = import "../make/build.ncl" in
let openssl = import "../openssl/build.ncl" in
let patch = import "../patch/build.ncl" in
let readline = import "../readline/build.ncl" in
let toolchain = import "../toolchain/build.ncl" in

let version = "1.8.1.3" in
{
  name = "socat",
  build_deps = [
    { file = "build.sh" } | Local,
    # OpenSSL 4 made ASN1_STRING opaque; xio-openssl.c read iPAddress->data / ->length
    # directly. Debian's 1.8.1.3-2 patch (Fedora carries the identical change); a no-op on 3.x.
    # Drop it when upstream switches to ASN1_STRING_get0_data() / ASN1_STRING_length().
    { file = "0001-openssl-4-asn1-string-accessors.patch" } | Local,
    {
      # Mirrored from http://www.dest-unreach.org/socat/download/socat-%{version}.tar.gz
      # (upstream is HTTP-only; we mirror to gominimal GCS so the
      # PR-update fetch has the same HTTPS integrity story as every
      # other package — see gominimal/pkgs#172).
      url = "gs://minimal-staging-archives/socat-%{version}.tar.gz",
      sha256 = "06602ffd591e98c75b3dc1d66f0f19136cc666b0b2d95caad987d6ab2cb28097",
      extract = true,
      strip_prefix = "socat-%{version}",
    } | Source,
    base-build,
    make,
    patch,
    toolchain,
  ],
  runtime_deps = [
    coreutils, # usr/bin/env needed by some executable scripts
    glibc,
    openssl,
    readline,
  ],

  cmd = "./build.sh",
  build_args = {
    include version,
  },

  outputs = {
    bins = { glob = "usr/bin/*" } | OutputBin,
    mans = { glob = "usr/share/man/**" } | OutputData,
  },

  attrs =
    {
      upstream_version = version,
      # socat's upstream (dest-unreach.org) is HTTP-only and fits no
      # source_provenance category, so version discovery resolves via repology
      # (newest = 1.8.1.3). The gs:// mirror re-fetch on a bump pulls the real
      # tarball from dest-unreach.org via pkgmgr's NAME_KEYED_UPSTREAMS
      # (gominimal/pkgmgr-rs#449; tracking issue #441).
      repology_project = "socat",
      license_spdx = "GPL-2.0-only WITH openvpn-openssl-exception",
    } | Attrs,

  tests.smoketest =
    standaloneTest "/usr/bin/socat -V",
} | BuildSpec
