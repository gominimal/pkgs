let { standaloneTest, Attrs, BuildSpec, Local, OutputBin, OutputData, OutputLib, Source, .. } = import "minimal.ncl" in
let { target, .. } = import "config.ncl" in
# base
let bash-bootstrap = import "../bash-bootstrap/build.ncl" in
let coreutils = import "../coreutils/build.ncl" in
let diffutils = import "../diffutils/build.ncl" in
let grep = import "../grep/build.ncl" in
let gawk-bootstrap = import "../gawk-bootstrap/build.ncl" in
let make = import "../make/build.ncl" in
let perl = import "../perl/build.ncl" in
let sed = import "../sed/build.ncl" in
# toolchain
let binutils = import "../binutils/build.ncl" in
let gcc = import "../gcc/build.ncl" in
let glibc = import "../glibc/build.ncl" in
let linux_headers = import "../linux_headers/build.ncl" in
let zlib = import "../zlib/build.ncl" in

let version = "2.47" in
{
  name = "binutils",
  build_deps = [
    {
      url = "gs://minimal-staging-archives/binutils-%{version}.tar.xz",
      sha256 = "154ab23b60070e8f27013c22977f1129425d67d1e8acd6e13010e617811e4cff",
      extract = true,
    } | Source,
    { file = "build.sh" } | Local,
    # base
    bash-bootstrap,
    coreutils,
    diffutils,
    gawk-bootstrap,
    grep,
    make,
    perl,
    sed,
    # toolchain
    binutils,
    gcc,
    linux_headers,
  ],
  runtime_deps = [
    glibc,
    zlib,
    # No gcc-runtime: binutils is in gcc's build graph (gcc_runtime_guard.py
    # rule 4). gprofng was its only C++ part, so it is not built (build.sh).
  ],

  cmd = "./build.sh",
  build_args = {
    include version,
  },

  outputs = {
    addr2line = { glob = "usr/bin/addr2line" } | OutputBin,
    ar = { glob = "usr/bin/ar" } | OutputBin,
    as = { glob = "usr/bin/as" } | OutputBin,
    cppfilt = { glob = "usr/bin/c++filt" } | OutputBin,
    elfedit = { glob = "usr/bin/elfedit" } | OutputBin,
    gp = { glob = "usr/bin/{gp,gprof}*", allow_missing_interpreter = true } | OutputBin,
    ld = { glob = "usr/bin/ld*" } | OutputBin,
    nm = { glob = "usr/bin/nm" } | OutputBin,
    objcopy = { glob = "usr/bin/objcopy" } | OutputBin,
    objdump = { glob = "usr/bin/objdump" } | OutputBin,
    ranlib = { glob = "usr/bin/ranlib" } | OutputBin,
    readelf = { glob = "usr/bin/readelf" } | OutputBin,
    size = { glob = "usr/bin/size" } | OutputBin,
    strings = { glob = "usr/bin/strings" } | OutputBin,
    strip = { glob = "usr/bin/strip" } | OutputBin,

    libs = { glob = "usr/lib/*.{a,so*}" } | OutputLib,

    ltconfigs = { glob = "usr/lib/*.la" } | OutputData,
    ldscripts = { glob = "usr/lib/ldscripts/*" } | OutputData,

    bfdplugins = { glob = "usr/lib/bfd-plugins/**" } | OutputLib,

    includes = { glob = "usr/include/**" } | OutputData,
  },

  attrs =
    {
      upstream_version = version,
      license_spdx = "(GPL-2.0-only AND GPL-3.0-only AND LGPL-2.0-only)",
      repology_project = "binutils",
      source_provenance = {
        category = 'GnuProject,
        name = "binutils",
      },
    } | Attrs,

  replace_on_cycle =
    {
      name = "binutils (prebuilt)",
      prebuilt = true,
      build_deps = [
        match {
          { arch = 'Amd64, .. } =>
            {
              # gominimal/bootstrap gen-16 object (generations/gen-16/manifest.json): binutils-2.46-glibc-seed,
              # the same binutils on the plain /usr/lib/ld-linux-x86-64.so.2 loader with no RUNPATH
              # (bootstrap#12). gen-13's binutils-2.46-glibc named the glibc-bedrock-2.42 loader, which a
              # build without the bedrock tree cannot exec (`as` fails; minimermetic's hermetic glibc pass).
              url = "gs://minimal-bootstrap/gen-16/sha256/741ece75ff16f44bb8ddfb14134d0f5dcc7baeae3ab850aed367396ad2e2080a/binutils-2.46-glibc-seed-2.46.0-x86_64.tar.zst",
              sha256 = "741ece75ff16f44bb8ddfb14134d0f5dcc7baeae3ab850aed367396ad2e2080a",
              extract = true,
            } | Source,
          { arch = 'Arm64, .. } =>
            {
              # gominimal/bootstrap gen-13 object (generations/gen-13/manifest.json)
              url = "gs://minimal-bootstrap/gen-13/sha256/a82662cb14ff1034a120844c3337ce3c3b95cca4514d9da0b33a442d234d2101/binutils-2.41-aarch64.tar.zst",
              sha256 = "a82662cb14ff1034a120844c3337ce3c3b95cca4514d9da0b33a442d234d2101",
              extract = true,
            } | Source,
        } target,
      ],
      runtime_deps = [
        glibc,
        zlib,
      ],
      outputs =
        {
          usr_bin = { glob = "usr/bin/**/*" } | OutputLib,
          usr_lib = { glob = "usr/lib/**/*" } | OutputLib,
          usr_include = { glob = "usr/include/**/*" } | OutputLib,
          usr_share = { glob = "usr/share/**/*" } | OutputLib,
        }
        & (
          match {
            { arch = 'Amd64, .. } => {},
            # The arm64 object also installs the target tool dir
            # (usr/aarch64-linux-gnu/{bin,lib/ldscripts}): gcc runs as and ld
            # from it. Under the registry spec a prebuilt keeps only what its
            # output globs name (gominimal/arch#183, D-24).
            { arch = 'Arm64, .. } => { target_tools = { glob = "usr/aarch64-linux-gnu/**/*" } | OutputLib },
          } target
        ),
    } | BuildSpec,

  tests = {
    smoketest = standaloneTest "/usr/bin/ld --version",
  },
} | BuildSpec
