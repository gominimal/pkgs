let { Attrs, BuildSpec, Local, OutputBin, OutputData, OutputLib, Source, Test, .. } = import "minimal.ncl" in
let base-build = import "../base-build/build.ncl" in
let bash-bootstrap = import "../bash-bootstrap/build.ncl" in
let coreutils = import "../coreutils/build.ncl" in
let toolchain = import "../toolchain/build.ncl" in
let make = import "../make/build.ncl" in
let perl = import "../perl/build.ncl" in

let nspr = import "../nspr/build.ncl" in
let zlib = import "../zlib/build.ncl" in
let sqlite = import "../sqlite/build.ncl" in
let glibc = import "../glibc/build.ncl" in

let version = "3.135" in
{
  name = "nss",
  build_deps = [
    { file = "build.sh" } | Local,
    {
      url = "gs://minimal-staging-archives/nss-%{version}.tar.gz",
      sha256 = "47d7eee0f01d71180545ab3f20b55bbfafca7420ae764b2e0ef3cf5fbf93f819",
      extract = true,
      strip_prefix = "nss-%{version}",
    } | Source,
    base-build,
    make,
    toolchain,
    perl,
  ],
  runtime_deps = [
    nspr,
    zlib,
    sqlite,
    glibc,
  ],

  cmd = "./build.sh",

  outputs = {
    libs = { glob = "usr/lib/lib{nss3,nssutil3,smime3,ssl3,softokn3,freeblpriv3}.so*" } | OutputLib,
    bins = { glob = "usr/bin/{certutil,pk12util}" } | OutputBin,
    includes = { glob = "usr/include/nss/**" } | OutputData,
    pkgconfigs = { glob = "usr/lib/pkgconfig/nss.pc" } | OutputData,
  },
  attrs =
    {
      upstream_version = version,
      license_spdx = "MPL-2.0",
    } | Attrs,

  tests = {
    # A certificate is valid while its CA is trusted, and not after.
    tls_trust =
      {
        class = 'Standalone,
        test_deps = [bash-bootstrap, coreutils],
        cmds = [
          [
            "/bin/bash",
            "-c",
            m%"
              set -eu
              refuse() { if "$@"; then echo "accepted but must be refused: $*" >&2; exit 1; fi; }
              mkdir db
              certutil -N -d sql:db --empty-password
              head -c 64 /dev/urandom > noise
              gen() { certutil -S -d sql:db -z noise -k ec -q nistp256 -v 12 "$@"; }
              printf 'y\n\nn\n' | gen -n ca -s CN=ca -x -t C,, -m 1 -2 > /dev/null
              gen -n leaf -s CN=leaf -c ca -t ,, -m 2
              # Usage V: a TLS server certificate.
              certutil -V -d sql:db -n leaf -u V
              certutil -M -d sql:db -n ca -t ,,
              refuse certutil -V -d sql:db -n leaf -u V
            "%,
          ],
        ],
      } | Test,
  },
} | BuildSpec
