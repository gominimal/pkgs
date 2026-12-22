let { subsetOf, Attrs, BuildSpec, Local, OutputBin, OutputData, OutputLib, Source, Test, .. } = import "minimal.ncl" in
let gcc-runtime = import "../gcc-runtime/build.ncl" in
let base-build = import "../base-build/build.ncl" in
let bash-bootstrap = import "../bash-bootstrap/build.ncl" in
let coreutils = import "../coreutils/build.ncl" in
let make = import "../make/build.ncl" in
let pkgconf = import "../pkgconf/build.ncl" in
let toolchain = import "../toolchain/build.ncl" in
let glibc = import "../glibc/build.ncl" in
let bdwgc = import "../bdwgc/build.ncl" in
let gmp = import "../gmp/build.ncl" in
let libffi = import "../libffi/build.ncl" in
let libunistring = import "../libunistring/build.ncl" in
let tar = import "../tar/build.ncl" in
let xz = import "../xz/build.ncl" in
let readline = import "../readline/build.ncl" in # the REPL; guile-readline.so links it
let bash = import "../bash/build.ncl" in # guild, guile-config, guile-snarf and guile-tools are /bin/sh scripts

# GNU Guile, built from its C sources: build.sh deletes the tarball's prebuilt .go bytecode, so every
# compiled module comes from the C interpreter bootstrapping the compiler. The one pre-generated input
# kept is module/ice-9/psyntax-pp.scm, the macro expander expanded by itself (Scheme source).
let version = "3.0.12" in
{
  name = "guile",
  build_deps = [
    { file = "build.sh" } | Local,
    {
      url = "gs://minimal-staging-archives/guile-%{version}.tar.xz",
      sha256 = "3054cf7d383eb94c3e197e0cfb1389c3da07d2259a918a4166eb257badba5359",
      # untarred by build.sh: prebuilt/<triple>/Makefile.in are hard links, which extraction drops
      extract = false,
    } | Source,
    base-build,
    make,
    pkgconf,
    toolchain,
    bdwgc,
    gmp,
    libffi,
    libunistring,
    tar,
    xz,
    readline,
  ],
  runtime_deps = [
    # glibc dlopens libgcc_s.so.1 to unwind on pthread_exit and aborts without it.
    # A dlopen is not DT_NEEDED, so missing-runtime_deps can't see it.
    subsetOf gcc-runtime ["libgcc"],
    glibc,
    bdwgc,
    gmp,
    libffi,
    libunistring,
    readline,
    bash,
  ],

  cmd = "./build.sh",
  build_args = {
    include version,
  },
  outputs = {
    guile_bin = { glob = "usr/bin/guile" } | OutputBin,
    guild = { glob = "usr/bin/guild" } | OutputBin,
    guile_config = { glob = "usr/bin/guile-config" } | OutputBin,
    guile_snarf = { glob = "usr/bin/guile-snarf" } | OutputBin,
    guile_tools = { glob = "usr/bin/guile-tools" } | OutputBin,
    libs = { glob = "usr/lib/*.so*" } | OutputLib,
    # compiled modules (.go files are ELF) and the readline extension, loaded by guile itself
    modules = { glob = "usr/lib/guile/**", allow_executable = true } | OutputData,
    pkgconfigs = { glob = "usr/lib/pkgconfig/**" } | OutputData,
    includes = { glob = "usr/include/**" } | OutputData,
    # Scheme sources and aclocal macros
    share = { glob = "usr/share/{guile,aclocal}/**" } | OutputData,
  },

  attrs =
    {
      upstream_version = version,
      # libguile and most modules are LGPL; guile-readline (readline.c, ice-9/readline.scm) and the elisp
      # compiler (language/elisp/compile-tree-il.scm) are GPL-3.0-or-later, and both are installed.
      license_spdx = "LGPL-3.0-or-later AND GPL-3.0-or-later",
      repology_project = "guile",
      build_cost_multiple = 2,
      source_provenance = {
        category = 'GnuProject,
        name = "guile",
      },
    } | Attrs,

  tests = {
    eval =
      {
        class = 'Standalone,
        test_deps = [bash-bootstrap, coreutils],
        cmds = [
          ["/bin/bash", "-c", "test \"$(GUILE_AUTO_COMPILE=0 guile -c '(display (version))')\" = %{version}"],
          ["/bin/bash", "-c", "test \"$(GUILE_AUTO_COMPILE=0 guile -c '(use-modules (srfi srfi-1)) (display (fold + 0 (iota 101)))')\" = 5050"],
        ],
      } | Test,
  },
} | BuildSpec
