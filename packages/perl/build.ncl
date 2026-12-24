let { standaloneTest, Attrs, BuildSpec, Local, OutputBin, OutputData, OutputLib, Source, .. } = import "minimal.ncl" in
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
    smoketest = standaloneTest "/usr/bin/perl -v",
  },
} | BuildSpec
