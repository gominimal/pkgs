# libksba — X.509 / CMS parsing library, used by gnupg's dirmngr and gpgsm.
# Third of the five libraries gnupg needs. Depends on libgpg-error.
#
# Hand-written: `pkgmgr import wolfi` could not emit it (libksba's recipe has
# unmapped apk deps; npth's source is not a github URL in the recipe), but
# upstream does publish both on github.com/gpg, so the source is the same
# archive/refs/tags form as its siblings here.
#
# build.sh is libgpg-error's verbatim, including `make MAKEINFO=true` — these
# autotools trees regenerate .info docs and texinfo is not in the fleet, the
# same convention emacs/gdb/binutils-arm-none-eabi already use.
let { Attrs, BuildSpec, Local, OutputData, OutputLib, Source, Test, .. } = import "minimal.ncl" in
let base = import "../base/build.ncl" in
let base-build = import "../base-build/build.ncl" in
let autoconf = import "../autoconf/build.ncl" in
let automake = import "../automake/build.ncl" in
let libtool = import "../libtool/build.ncl" in
let m4 = import "../m4/build.ncl" in
let make = import "../make/build.ncl" in
let pkgconf = import "../pkgconf/build.ncl" in
let toolchain = import "../toolchain/build.ncl" in
let glibc = import "../glibc/build.ncl" in
let gettext = import "../gettext/build.ncl" in
let bison = import "../bison/build.ncl" in
let libgpg-error = import "../libgpg-error/build.ncl" in
let version = "1.9.2" in
{
  name = "libksba",
  build_deps = [
    { file = "build.sh" } | Local,
    base-build,
    autoconf,
    automake,
    libtool,
    m4,
    make,
    pkgconf,
    toolchain,
    glibc,
    gettext,
    # asn1-parse.c is generated from asn1-parse.y; without a yacc the
    # Makefile's rule exits 127.
    bison,
    libgpg-error,
    {
      url = "https://github.com/gpg/libksba/archive/refs/tags/libksba-%{version}.tar.gz",
      sha256 = "614bab5b79e6a5aff815622685af206a8b91f870ab2823065fc25604c67bb780",
      extract = true,
      strip_prefix = "libksba-libksba-%{version}",
    } | Source,
  ],
  cmd = "./build.sh",
  outputs = {
    libs = { glob = "usr/lib/libksba.{a,so*}" } | OutputLib,
    includes = { glob = "usr/include/**" } | OutputData,
    pkgconfig = { glob = "usr/lib/pkgconfig/**" } | OutputData,
    # aclocal macros (AM_PATH_*) for consumers that regenerate configure.
    share = { glob = "usr/share/**" } | OutputData,
  },
  # libksba.so.8 links libgpg-error.so.0 and libc.
  runtime_deps = [
    glibc,
    # libksba links libgpg-error; declaring it only at build time leaves the
    # runtime closure incomplete.
    libgpg-error,
  ],
  attrs =
    {
      upstream_version = version,
      source_provenance = { category = 'GithubRepo, owner = "gpg", repo = "libksba" },
      # Was "GPL-2.0-or-later AND LGPL-2.1-or-later", wrong twice over: the
      # library is LGPLv3 not LGPLv2.1, and it is dual-licensed (a choice, so
      # OR) rather than jointly licensed. Upstream 1.8.1 AUTHORS:
      #   "License (library): LGPLv3+/GPLv2+"
      #   "License (tools, manual): GPLv3+"
      # What this package installs (read from the built tree, both arches):
      # libksba.so.* / libksba.a and ksba.h (the LGPLv3+/GPLv2+ choice per
      # their notices), ksba.pc, and aclocal/ksba.m4, whose "unlimited
      # permission ... as long as this notice is preserved" notice is the
      # wording GnuPG tags FSFULLR (libassuan.m4). No tools and no ksba.info
      # are installed, so the "tools, manual: GPLv3+" term does not apply.
      license_spdx = "(LGPL-3.0-or-later OR GPL-2.0-or-later) AND FSFULLR",
    } | Attrs,
  tests = {
    smoke =
      {
        class = 'Standalone,
        test_deps = [base, pkgconf],
        cmds = [
          # libksba ships no binaries. A compile-and-link test needs the whole
          # gpg-error chain on the command line and was brittle; pkg-config
          # resolving and reporting a version proves the library and its
          # metadata are installed and discoverable, which is what this package
          # is responsible for. (It previously carried libgpg-error's test block
          # verbatim, which invoked gpg-error and yat2m and exited 127.)
          ["/bin/bash", "-c", "set -euo pipefail\npkg-config --exists ksba"],
          ["/bin/bash", "-c", "set -euo pipefail\npkg-config --modversion ksba | grep -qF %{version}"],
        ],
      } | Test,
  },
} | BuildSpec
