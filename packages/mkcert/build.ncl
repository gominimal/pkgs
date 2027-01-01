# Imported from Wolfi `mkcert` by `pkgmgr import-wolfi` (go build),
# with outputs + runtime_deps refined from a verified `minimal package` build.
let { Attrs, BuildSpec, Local, Needs, OutputBin, Source, Test, .. } = import "minimal.ncl" in
let base-build = import "../base-build/build.ncl" in
let bash-bootstrap = import "../bash-bootstrap/build.ncl" in
let coreutils = import "../coreutils/build.ncl" in
let go = import "../go/build.ncl" in
let toolchain = import "../toolchain/build.ncl" in
let glibc = import "../glibc/build.ncl" in
let openssl = import "../openssl/build.ncl" in
let version = "1.4.4" in
{
  name = "mkcert",
  build_deps = [
    { file = "build.sh" } | Local,
    {
      url = "gs://minimal-staging-archives/FiloSottile/mkcert/v%{version}.tar.gz",
      sha256 = "32bd5519581bf0b03f53e5b22721692b99f39ab5b161dc27532c51eafa512ca9",
      extract = true,
      strip_prefix = "mkcert-%{version}",
    } | Source,
    base-build,
    go,
    toolchain,
  ],
  needs =
    {
      dns = {},
      internet = {},
    } | Needs,
  cmd = "./build.sh",
  build_args = {
    include version,
  },
  outputs = {
    mkcert = { glob = "usr/bin/mkcert" } | OutputBin,
  },
  runtime_deps = [glibc],
  attrs =
    {
      upstream_version = version,
      source_provenance = { category = 'GithubRepo, owner = "FiloSottile", repo = "mkcert" },
      license_spdx = "BSD-3-Clause",
    } | Attrs,
  tests = {
    # The certificate verifies against its own CA and address, and no other.
    issued_cert_verifies =
      {
        class = 'Standalone,
        test_deps = [bash-bootstrap, coreutils, openssl],
        cmds = [
          [
            "/bin/bash",
            "-c",
            m%"
              set -eu
              refuse() { if "$@"; then echo "accepted but must be refused: $*" >&2; exit 1; fi; }
              export HOME="$PWD" TRUST_STORES=none
              mkdir a b
              CAROOT=$PWD/a mkcert -cert-file leaf.pem -key-file leaf.key 127.0.0.1
              CAROOT=$PWD/b mkcert -cert-file b.pem -key-file b.key 127.0.0.1
              verify() { openssl verify -no-CApath -no-CAstore -CAfile "$1" -purpose sslserver -verify_ip "$2" leaf.pem; }
              verify a/rootCA.pem 127.0.0.1
              refuse verify b/rootCA.pem 127.0.0.1
              refuse verify a/rootCA.pem 127.0.0.2
            "%,
          ],
        ],
      } | Test,
  },
} | BuildSpec
