let { standaloneTest, Attrs, BuildSpec, Local, OutputBin, OutputData, OutputLib, Source, Test, .. } = import "minimal.ncl" in
let { target, .. } = import "config.ncl" in
# base
let bash = import "../bash/build.ncl" in
let bash-bootstrap = import "../bash-bootstrap/build.ncl" in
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

  locales = { glob = "usr/share/locale/**" } | OutputData,

  includes = { glob = "usr/include/**" } | OutputData,
}
in

let sources = import "sources.ncl" in
let version = sources.version in
{
  name = "glibc",
  build_deps =
    sources.files
    @ [
      { file = "build.sh" } | Local,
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
    # Sessions run with LANG=C.UTF-8. `locale` warns on stderr when LANG names a
    # locale that cannot be loaded.
    c_utf8_loads =
      {
        class = 'Standalone,
        test_deps = [bash-bootstrap],
        cmds = [
          ["/bin/bash", "-c", "out=$(LANG=C.UTF-8 LC_ALL= locale 2>&1 >/dev/null); [ -z \"$out\" ] || { echo \"$out\" >&2; exit 1; }; [ \"$(LC_ALL=C.UTF-8 locale charmap)\" = UTF-8 ]"],
          ["/bin/bash", "-c", "[ \"$(LC_ALL=en_US.UTF-8 locale charmap)\" = UTF-8 ]"],
        ],
      } | Test,
  },
} | BuildSpec
