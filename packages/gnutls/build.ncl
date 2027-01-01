let { subsetOf, Attrs, BuildSpec, Local, OutputBin, OutputData, OutputLib, Source, Test, .. } = import "minimal.ncl" in
let gcc-runtime = import "../gcc-runtime/build.ncl" in
let base-build = import "../base-build/build.ncl" in
let bash-bootstrap = import "../bash-bootstrap/build.ncl" in
let coreutils = import "../coreutils/build.ncl" in
let grep = import "../grep/build.ncl" in
let ca-certificates = import "../ca-certificates/build.ncl" in
let glibc = import "../glibc/build.ncl" in
let gmp = import "../gmp/build.ncl" in
let libidn2 = import "../libidn2/build.ncl" in
let libtasn1 = import "../libtasn1/build.ncl" in
let libunistring = import "../libunistring/build.ncl" in
let make = import "../make/build.ncl" in
let nettle = import "../nettle/build.ncl" in
let pkgconf = import "../pkgconf/build.ncl" in
let toolchain = import "../toolchain/build.ncl" in

let version = "3.8.14" in
# The gnupg.org directory is the major.minor series (v3.8/).
let api = std.string.join "." (std.array.slice 0 2 (std.string.split "." version)) in
{
  name = "gnutls",
  build_deps = [
    { file = "build.sh" } | Local,
    {
      url = "https://www.gnupg.org/ftp/gcrypt/gnutls/v%{api}/gnutls-%{version}.tar.xz",
      sha256 = "7e2d258071f5db9620aa7ff34259331d004f7beafa3eb18560cfaf60acfbf02a",
      extract = true,
      strip_prefix = "gnutls-%{version}",
    } | Source,
    base-build,
    make,
    pkgconf,
    toolchain,
  ],
  runtime_deps = [
    ca-certificates,
    glibc,
    gmp,
    libidn2,
    libtasn1,
    libunistring,
    nettle,
    # libgnutlsxx is C++: NEEDs libstdc++ and libgcc_s.
    subsetOf gcc-runtime ["libgcc", "libstdcpp"],
  ],

  cmd = "./build.sh",

  outputs = {
    gnutls-cli-debug = { glob = "usr/bin/gnutls-cli-debug" } | OutputBin,
    gnutls-serv = { glob = "usr/bin/gnutls-serv" } | OutputBin,
    gnutls-cli = { glob = "usr/bin/gnutls-cli" } | OutputBin,
    certtool = { glob = "usr/bin/certtool" } | OutputBin,
    psktool = { glob = "usr/bin/psktool" } | OutputBin,
    ocsptool = { glob = "usr/bin/ocsptool" } | OutputBin,
    libs = { glob = "usr/lib/libgnutls*.so*" } | OutputLib,
    includes = { glob = "usr/include/gnutls/**" } | OutputData,
    pkgconfigs = { glob = "usr/lib/pkgconfig/**" } | OutputData,
  },

  attrs =
    {
      upstream_version = version,
      license_spdx = "(GPL-3.0-only AND LGPL-2.1-only)",
      # Vuln-scan identity. GnuProject → pkg:generic/gnu/gnutls, which the
      # cpe_remap maps to NVD's gnu:gnutls — without this, gnutls is "dark"
      # (no provenance → never queried → reported 0/0/0 despite real CVEs).
      source_provenance = {
        category = 'GnuProject,
        name = "gnutls",
      },
    } | Attrs,

  tests = {
    # A certificate from the given CA is accepted, one from another CA is refused.
    tls_trust =
      {
        class = 'Standalone,
        test_deps = [bash-bootstrap, coreutils, grep],
        cmds = [
          [
            "/bin/bash",
            "-c",
            m%"
              set -eu
              exec 3>&2
              # Reports on 3, so a caller can redirect the refused command's own output.
              refuse() { if "$@"; then echo "accepted but must be refused: $*" >&3; exit 1; fi; }
              printf 'cn=ca\nca\ncert_signing_key\nexpiration_days=2\n' > ca.tmpl
              printf 'cn=leaf\nip_address=127.0.0.1\ntls_www_server\nsigning_key\nexpiration_days=2\n' > leaf.tmpl
              for k in ca other leaf; do certtool --generate-privkey --key-type=ecdsa --outfile $k.key 2>/dev/null; done
              for k in ca other; do certtool --generate-self-signed --load-privkey $k.key --template ca.tmpl --outfile $k.pem 2>/dev/null; done
              certtool --generate-certificate --load-privkey leaf.key --load-ca-certificate ca.pem --load-ca-privkey ca.key --template leaf.tmpl --outfile leaf.pem 2>/dev/null
              gnutls-serv --quiet --http --port 18446 --x509certfile leaf.pem --x509keyfile leaf.key & srv=$!
              trap 'kill $srv' EXIT
              for _ in $(seq 100); do (exec 3<>/dev/tcp/127.0.0.1/18446) 2>/dev/null && break; sleep 0.1; done
              gnutls-cli --x509cafile ca.pem -p 18446 127.0.0.1 < /dev/null > ok.log
              grep -q 'certificate is trusted' ok.log
              refuse gnutls-cli --x509cafile other.pem -p 18446 127.0.0.1 < /dev/null > bad.log 2>&1
              grep -q 'issuer is unknown' bad.log
            "%,
          ],
        ],
      } | Test,
  },
} | BuildSpec
