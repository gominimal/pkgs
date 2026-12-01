let { Attrs, BuildSpec, Local, OutputData, OutputLib, Source, Test, .. } = import "minimal.ncl" in
let toolchain = import "../toolchain/build.ncl" in
let { target, .. } = import "config.ncl" in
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
let perl = import "../perl/build.ncl" in
let sed = import "../sed/build.ncl" in
let tar = import "../tar/build.ncl" in
let xz = import "../xz/build.ncl" in
# toolchain
let binutils = import "../binutils/build.ncl" in
let gcc = import "../gcc/build.ncl" in
let glibc = import "../glibc/build.ncl" in
let linux_headers = import "../linux_headers/build.ncl" in
# other
let m4 = import "../m4/build.ncl" in
let version = "6.3.0" in
{
  name = "gmp",
  build_deps = [
    { file = "build.sh" } | Local,
    {
      url = "https://mirrors.kernel.org/gnu/gmp/gmp-%{version}.tar.xz",
      sha256 = "a3c2b80201b89e68616f4ad30bc66aee4927c3ce50e33929ca819d5c43538898"
    } | Source,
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
    perl,
    sed,
    tar,
    xz,
    # toolchain
    binutils,
    gcc,
    linux_headers,
    # other
    m4
  ],
  runtime_deps = [
    glibc,
    # No gcc-runtime: gmp is in gcc's build graph (gcc_runtime_guard.py
    # rule 4), so the C++ interface, which needs libstdc++, is the gmpxx
    # package.
  ],

  cmd = "./build.sh",
  outputs = {
    libs = { glob = "usr/lib/*.{a,so*}" } | OutputLib,

    ltconfigs = { glob = "usr/lib/*.la" } | OutputData,
    pkgconfigs = { glob = "usr/lib/pkgconfig/**" } | OutputData,

    infos = { glob = "usr/share/info/*.info" } | OutputData,
    includes = { glob = "usr/include/**" } | OutputData,
  },
  replace_on_cycle =
    {
      name = "gmp (prebuilt)",
      prebuilt = true,
      build_deps = [
        match {
          { arch = 'Amd64, .. } =>
            {
              # gominimal/bootstrap gen-13 object (generations/gen-13/manifest.json)
              url = "gs://minimal-bootstrap/gen-13/sha256/7c59c8784fca293381dd717f56012164d1a171376bcf08b9528483eb1ed40ca9/gmp-x86_64.tar.zst",
              sha256 = "7c59c8784fca293381dd717f56012164d1a171376bcf08b9528483eb1ed40ca9",
              extract = true,
            } | Source,
          { arch = 'Arm64, .. } =>
            {
              # gominimal/bootstrap gen-13 object (generations/gen-13/manifest.json)
              url = "gs://minimal-bootstrap/gen-13/sha256/3da7136908ee2d63673fe320a60ee245b9220e56ac959afcd93f8d60f5da2443/gmp-aarch64.tar.zst",
              sha256 = "3da7136908ee2d63673fe320a60ee245b9220e56ac959afcd93f8d60f5da2443",
              extract = true,
            } | Source,
        } target,
      ],
      # The package is built --disable-cxx (libgmpxx is the gmpxx package),
      # but this pinned object still ships libgmpxx.so.4, which NEEDs
      # libstdc++.so.6 and libgcc_s.so.1. In an inline spec a name means that
      # package's replace_on_cycle spec (arch registry spec D-29,
      # gominimal/arch#206), so `gcc` here is the prebuilt gcc, which has
      # both. gcc_runtime_guard.py allows whole `gcc` in exactly this list
      # (BREAKER_WHOLE_GCC_ALLOWED); a gcc-runtime subset would put
      # gcc-runtime's recipe into gcc's spec hash.
      runtime_deps = [
        gcc,
        glibc,
      ],
      outputs = {
        usr = { glob = "usr/**/*" } | OutputLib,
      },
    } | BuildSpec,
  attrs =
    {
      upstream_version = version,
      license_spdx = "LGPL-3.0-or-later OR GPL-2.0-or-later",
      source_provenance = {
        category = 'GnuProject,
        name = "gmp",
      },
    } | Attrs,

  tests = {
    smoketest =
      {
        class = 'Standalone,
        test_deps = [bash-bootstrap, toolchain],
        cmds = [
          [
            "/usr/bin/bash",
            "-c",
            m%%"
              set -e
              gcc -x c - -o t -lgmp <<'EOF'
              #include <gmp.h>
              int main(void) { mpz_t a; mpz_init_set_ui(a, 2); mpz_pow_ui(a, a, 100);
                int ok = mpz_sizeinbase(a, 2) == 101 && gmp_version[0] != 0; mpz_clear(a); return ok ? 0 : 1; }
              EOF
              ./t
            "%%
          ],
        ],
      } | Test,
  },
} | BuildSpec
