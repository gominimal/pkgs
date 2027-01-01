let { Attrs, BuildSpec, Local, OutputBin, OutputData, OutputLib, Source, Test, .. } = import "minimal.ncl" in
let base-build = import "../base-build/build.ncl" in
let bash-bootstrap = import "../bash-bootstrap/build.ncl" in
let coreutils = import "../coreutils/build.ncl" in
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
    base-build,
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
    # Published test vectors match, and a changed input does not.
    known_answers =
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
              has() { case "$1" in *"$2"*) ;; *) echo "got $1, not $2" >&2; return 1 ;; esac; }
              sha256() { printf %s "$1" | nettle-hash -a sha256 | tr -d ' \n'; }
              pbkdf2() { printf %s "$1" | nettle-pbkdf2 -i 1 -l 32 salt | tr -d ' \n'; }
              # FIPS 180-2 "abc", and the PBKDF2-HMAC-SHA256 vector of RFC 7914 section 11.
              abc=ba7816bf8f01cfea414140de5dae2223b00361a396177a9cb410ff61f20015ad
              passwd=55ac046e56e3089fec1691c22544b605f94185216dde0465e68b9d57c20dacbc
              has "$(sha256 abc)" $abc
              has "$(pbkdf2 passwd)" $passwd
              # A changed input gives another answer.
              refuse has "$(sha256 abd)" $abc
              refuse has "$(pbkdf2 passwe)" $passwd
            "%,
          ],
        ],
      } | Test,
  },
} | BuildSpec
