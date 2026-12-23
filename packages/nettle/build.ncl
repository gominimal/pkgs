let { Attrs, BuildSpec, Local, OutputBin, OutputData, OutputLib, Source, Test, .. } = import "minimal.ncl" in
let base = import "../base/build.ncl" in
let glibc = import "../glibc/build.ncl" in
let gmp = import "../gmp/build.ncl" in
let m4 = import "../m4/build.ncl" in
let make = import "../make/build.ncl" in
let toolchain = import "../toolchain/build.ncl" in

let version = "4.0" in
{
  name = "nettle",
  build_deps = [
    { file = "build.sh" } | Local,
    {
      url = "https://ftpmirror.gnu.org/nettle/nettle-%{version}.tar.gz",
      sha256 = "3addbc00da01846b232fb3bc453538ea5468da43033f21bb345cb1e9073f5094",
      extract = true,
      strip_prefix = "nettle-%{version}",
    } | Source,
    base,
    m4,
    make,
    toolchain,
  ],
  runtime_deps = [
    glibc,
    gmp,
  ],

  cmd = "./build.sh",

  outputs = {
    nettle-pbkdf2 = { glob = "usr/bin/nettle-pbkdf2" } | OutputBin,
    nettle-lfib-stream = { glob = "usr/bin/nettle-lfib-stream" } | OutputBin,
    nettle-hash = { glob = "usr/bin/nettle-hash" } | OutputBin,
    sexp-conv = { glob = "usr/bin/sexp-conv" } | OutputBin,
    pkcs1-conv = { glob = "usr/bin/pkcs1-conv" } | OutputBin,
    libs = { glob = "usr/lib/lib{nettle,hogweed}.so*" } | OutputLib,
    includes = { glob = "usr/include/nettle/**" } | OutputData,
    pkgconfigs = { glob = "usr/lib/pkgconfig/**" } | OutputData,
  },

  attrs =
    {
      upstream_version = version,
      license_spdx = "GPL-2.0-or-later OR LGPL-3.0-or-later",
      source_provenance = {
        category = 'GnuProject,
        name = "nettle",
      },
    } | Attrs,

  tests = {
    # Published test vectors.
    known_answers =
      {
        class = 'Standalone,
        test_deps = [base],
        cmds = [
          [
            "/bin/bash",
            "-c",
            m%"
              set -eu
              refuse() { if "$@"; then echo "accepted but must be refused: $*" >&2; exit 1; fi; }
              # FIPS 180-2 "abc", and the PBKDF2-HMAC-SHA256 vector of RFC 7914 section 11.
              h=$(printf abc | nettle-hash -a sha256 | tr -d ' \n')
              case "$h" in *ba7816bf8f01cfea414140de5dae2223b00361a396177a9cb410ff61f20015ad*) ;; *) echo "sha256: $h" >&2; exit 1 ;; esac
              k=$(printf passwd | nettle-pbkdf2 -i 1 -l 32 salt | tr -d ' \n')
              case "$k" in *55ac046e56e3089fec1691c22544b605f94185216dde0465e68b9d57c20dacbc*) ;; *) echo "pbkdf2: $k" >&2; exit 1 ;; esac
            "%,
          ],
        ],
      } | Test,
  },
} | BuildSpec
