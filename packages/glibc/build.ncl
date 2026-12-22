let { standaloneTest, Attrs, BuildSpec, Local, OutputBin, OutputData, OutputLib, Source, .. } = import "minimal.ncl" in
let { target, .. } = import "config.ncl" in
# base
let bash = import "../bash/build.ncl" in
let bzip2 = import "../bzip2/build.ncl" in
let coreutils = import "../coreutils/build.ncl" in
let diffutils = import "../diffutils/build.ncl" in
let file = import "../file/build.ncl" in
let findutils = import "../findutils/build.ncl" in
let gawk = import "../gawk/build.ncl" in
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
let bison = import "../bison/build.ncl" in
let m4 = import "../m4/build.ncl" in
let patch = import "../patch/build.ncl" in
let python-bootstrap = import "../python-bootstrap/build.ncl" in

let all_outputs = {
  # Technically a few binaries (xtrace, ldd) depend on bash, but we omit that dep given how low-level glibc is +
  # practical uses of those tools are in a shell environment anyway.
  bins = { glob = "usr/bin/**", allow_missing_interpreter = true } | OutputBin,
  sbins = { glob = "usr/sbin/**" } | OutputBin,
  etc = { glob = "etc/**/*" } | OutputData,

  libs = { glob = "usr/lib/*.{so*,a}", allow_data = true } | OutputLib, # libc.so is a linker script, not an ELF binary
  crts = { glob = "usr/lib/{crt,gcrt,grcrt,Mcrt,rcrt,Scrt}*.o" } | OutputLib,
  lib_audit = { glob = "usr/lib/audit/*.so*" } | OutputLib,
  lib_locale = { glob = "usr/lib/locale/**" } | OutputData,
  lib_gconv = { glob = "usr/lib/gconv/**", allow_data = true } | OutputLib,

  libexec_getconf = { glob = "usr/libexec/getconf/**" } | OutputLib,

  i18n = { glob = "usr/share/i18n/**" } | OutputData,
  locales = { glob = "usr/share/locale/**" } | OutputData,

  includes = { glob = "usr/include/**" } | OutputData,
}
in

let version = "2.44" in
{
  name = "glibc",
  build_deps = [
    { file = "build.sh" } | Local,
    {
      # Downloadable from: https://ftp.gnu.org/gnu/glibc/
      url = "gs://minimal-staging-archives/glibc-%{version}.tar.xz",
      sha256 = "37f600f2bef3c5e8300147059568b2a2e40a7ad6ccc65ce942556d49429cc667"
    } | Source,
    # glibc 2.44 release branch, `git diff glibc-2.44..a19add984c` of
    # sourceware release/2.44/master (2.44-95; header lists all 95 commits).
    # Fixes CVE-2026-19499 (63b53df549), CVE-2026-19542 (d6ff274313),
    # CVE-2026-77117 (6f9b2bfa50), CVE-2026-80489 (cb61572ea3),
    # CVE-2026-8674 (1f50262410), CVE-2026-18374 (0b4e41fc51 + 30950ce64d),
    # CVE-2026-86805 + CVE-2026-95818 (6b48c0b29c), CVE-2026-100290
    # (fcfb867c58), CVE-2026-115819 (063fdd4c7e), CVE-2026-121758
    # (625054f30f), CVE-2026-126765 (809fd7179d), CVE-2026-124024
    # (18d998ebe1), CVE-2026-121757 (a19add984c); also CVE-2026-84243
    # (438677ef49). Drop on the bump to 2.45.
    { file = "0001-glibc-2.44-release-branch-a19add984c.patch" } | Local,
    # CVE-2026-136270, OUTPUT_CHARSET not ignored in AT_SECURE programs
    # (GLIBC-SA-2026-0033): glibc master 360590d3b2, not yet on release/2.44.
    { file = "0002-CVE-2026-136270-intl-output-charset-at-secure.patch" } | Local,
    # CVE-2026-146838, CP1255 (and CP1258) MB_CUR_MAX of 1 lets wcrtomb and
    # wcsrtombs overflow (GLIBC-SA-2026-0036): glibc master 622b721b23, not
    # yet on release/2.44. Drop both once the 2.44 branch or 2.45 carries them.
    { file = "0003-CVE-2026-146838-cp1255-cp1258-mb-cur-max.patch" } | Local,
    # base
    bash,
    bzip2,
    coreutils,
    diffutils,
    file,
    findutils,
    gawk,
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
    glibc,
    linux_headers,
    # other
    bison,
    m4,
    # applies the release-branch patch above
    patch,
    # Not `python`: that would put python (and openssl) in gcc's build graph,
    # where gcc_runtime_guard rule 4 keeps them from taking libgcc_s from
    # gcc-runtime. See packages/python-bootstrap.
    python-bootstrap,
  ],

  cmd = "./build.sh",
  build_args = {
    include version,
  },

  outputs = all_outputs,
  attrs =
    {
      upstream_version = version,
      license_spdx = "(GPL-2.0-only AND LGPL-2.1-only)",
      repology_project = "glibc",
      source_provenance = {
        category = 'GnuProject,
        name = "glibc",
      },
    } | Attrs,

  replace_on_cycle =
    {
      name = "glibc (prebuilt)",
      prebuilt = true,
      build_deps = [
        match {
          { arch = 'Amd64, .. } =>
            {
              # gominimal/bootstrap gen-13 object (generations/gen-13/manifest.json)
              url = "gs://minimal-bootstrap/gen-13/sha256/231f7f3752eb1ecdf413aae53c1b6102f04e7cbf6e553e9e350cb99e0db61d9f/glibc-bedrock-2.42-2.42-x86_64.tar.zst",
              sha256 = "231f7f3752eb1ecdf413aae53c1b6102f04e7cbf6e553e9e350cb99e0db61d9f",
              extract = true,
            } | Source,
          { arch = 'Arm64, .. } =>
            {
              # gominimal/bootstrap gen-13 object (generations/gen-13/manifest.json)
              url = "gs://minimal-bootstrap/gen-13/sha256/3bca5e39988d3527a07d7aa6cff3b86eb8ef2eee3c1a90270e5bd24edf7290ad/glibc-bedrock-2.42-aarch64.tar.zst",
              sha256 = "3bca5e39988d3527a07d7aa6cff3b86eb8ef2eee3c1a90270e5bd24edf7290ad",
              extract = true,
            } | Source,
        } target,
      ],
      # Under the registry spec a prebuilt keeps only what its output globs name
      # (gominimal/arch#183, D-24), and the gen-13 objects hold more than the real
      # spec's globs: the glibc-bedrock-2.42 sysroot (gen-13 tools, the amd64 gcc
      # breaker among them, may still name its loader) and, on arm64, a second
      # copy of the libraries and crt objects under usr/lib64. Keep both until no
      # pinned object needs them.
      outputs =
        all_outputs
        & { bedrock = { glob = "usr/lib/glibc-bedrock-*/**", allow_data = true } | OutputLib }
        & (
          match {
            { arch = 'Amd64, .. } => {},
            { arch = 'Arm64, .. } => { lib64 = { glob = "usr/lib64/**", allow_data = true } | OutputLib },
          } target
        ),
    } | BuildSpec,

  tests = {
    smoketest = standaloneTest "/usr/bin/iconv --version",
  },
} | BuildSpec
