let { Attrs, BuildSpec, Local, OutputBin, OutputData, OutputLib, Source, Test, .. } = import "minimal.ncl" in
# base
let bash-bootstrap = import "../bash-bootstrap/build.ncl" in
let bzip2 = import "../bzip2/build.ncl" in
let coreutils = import "../coreutils/build.ncl" in
let diffutils = import "../diffutils/build.ncl" in
let file = import "../file/build.ncl" in
let findutils = import "../findutils/build.ncl" in
let gawk-bootstrap = import "../gawk-bootstrap/build.ncl" in
let grep = import "../grep/build.ncl" in
let gzip = import "../gzip/build.ncl" in
let make = import "../make/build.ncl" in
let patch = import "../patch/build.ncl" in
let sed = import "../sed/build.ncl" in
let tar = import "../tar/build.ncl" in
let xz = import "../xz/build.ncl" in
# toolchain
let binutils = import "../binutils/build.ncl" in
let gcc = import "../gcc/build.ncl" in
let glibc = import "../glibc/build.ncl" in
let linux_headers = import "../linux_headers/build.ncl" in
# other
let zlib = import "../zlib/build.ncl" in

let version = "5.44.0" in
{
  name = "perl",
  build_deps = [
    { file = "build.sh" } | Local,
    {
      url = "gs://minimal-staging-archives/perl-%{version}.tar.xz",
      sha256 = "505cf43912e9480495c344c70260452e32aa2a73c546a026b3f100053b23ce91"
    } | Source,
    # Security backports: fixed upstream in blead, not in 5.44.0. Drop them with
    # the first 5.44.x release that has them.
    # CVE-2026-15534: the regex engine's cache size overflows 32 bits on very
    # long strings, giving out-of-bounds reads and writes. Upstream commits
    # 568e6fd23886 and 54cf3d44cbbe, verbatim.
    { file = "CVE-2026-15534-1.patch" } | Local,
    { file = "CVE-2026-15534-2.patch" } | Local,
    # CVE-2026-82560: deeply nested =over makes Pod::Text loop and use up
    # memory. podlators commit 70510174f69e; the patch header says what was
    # adapted for the older podlators in perl 5.44.0.
    { file = "CVE-2026-82560.patch" } | Local,
    # base
    bash-bootstrap,
    bzip2,
    coreutils,
    diffutils,
    file,
    findutils,
    gawk-bootstrap,
    grep,
    gzip,
    make,
    patch,
    sed,
    tar,
    xz,
    # toolchain
    binutils,
    gcc,
    linux_headers,
  ],
  runtime_deps = [
    glibc,
    zlib,
  ],

  cmd = "./build.sh",
  build_args = {
    include version,
  },
  outputs = {
    bins = { glob = "usr/bin/*" } | OutputBin,
    perl_data = { glob = "usr/lib/perl*/**/*.{pl,pm,pod}" } | OutputData,
    perl_libexec = { glob = "usr/lib/perl*/**/*.so" } | OutputLib,

    mans = { glob = "usr/share/man/**" } | OutputData,
  },

  attrs =
    {
      upstream_version = version,
      license_spdx = "Artistic-1.0-Perl OR GPL-1.0-or-later",
      source_provenance = {
        category = 'GithubRepo,
        owner = "Perl",
        repo = "perl5",
      },
    } | Attrs,

  tests = {
    # SHA-256 is right, and taint mode refuses to write to an unchecked file name.
    digest_and_taint =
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
              perl -MDigest::SHA=sha256_hex -e 'exit(sha256_hex("abc") ne "ba7816bf8f01cfea414140de5dae2223b00361a396177a9cb410ff61f20015ad")'
              # Taint mode: data from outside must be checked before it names a file to write.
              refuse perl -T -e 'open(my $f, ">", $ARGV[0]) or die $!' tainted 2> taint.log
              grep -q 'Insecure dependency' taint.log
              test ! -e tainted
              perl -T -e '$ARGV[0] =~ /^(\w+)$/ or die; open(my $f, ">", $1) or die $!' checked
              test -e checked
            "%,
          ],
        ],
      } | Test,
  },
} | BuildSpec
