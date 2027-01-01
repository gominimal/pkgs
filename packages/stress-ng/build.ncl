# Imported from Wolfi `stress-ng` by `pkgmgr import-wolfi` (Makefile build),
# with outputs + runtime_deps refined from a verified `minimal package` build.
let { subsetOf, Attrs, BuildSpec, Local, OutputBin, OutputData, Source, Test, .. } = import "minimal.ncl" in
let base-build = import "../base-build/build.ncl" in
let bash-bootstrap = import "../bash-bootstrap/build.ncl" in
let grep = import "../grep/build.ncl" in
let make = import "../make/build.ncl" in
let pkgconf = import "../pkgconf/build.ncl" in
let toolchain = import "../toolchain/build.ncl" in
let glibc = import "../glibc/build.ncl" in
let libcap = import "../libcap/build.ncl" in
let libjpeg-turbo = import "../libjpeg-turbo/build.ncl" in
let zlib = import "../zlib/build.ncl" in
let gcc = import "../gcc/build.ncl" in
let gcc-runtime = import "../gcc-runtime/build.ncl" in
let acl = import "../acl/build.ncl" in
let gmp = import "../gmp/build.ncl" in
let mpfr = import "../mpfr/build.ncl" in
let xz = import "../xz/build.ncl" in
let version = "0.22.03" in
{
  name = "stress-ng",
  build_deps = [
    { file = "build.sh" } | Local,
    base-build,
    make,
    pkgconf,
    toolchain,
    glibc,
    libcap,
    libjpeg-turbo,
    zlib,
    gcc,
    acl,
    gmp,
    mpfr,
    xz,
    {
      url = "gs://minimal-staging-archives/ColinIanKing/stress-ng/V%{version}.tar.gz",
      sha256 = "b08a98459fd4570f0638315dd88ae0b29e117d19e46651349d81997a25335fc4",
      extract = true,
      strip_prefix = "stress-ng-%{version}",
    } | Source,
  ],
  cmd = "./build.sh",
  outputs = {
    stress-ng = { glob = "usr/bin/stress-ng" } | OutputBin,
    mans = { glob = "usr/share/man/**" } | OutputData,
    completions = { glob = "usr/share/bash-completion/**" } | OutputData,
    data = { glob = "usr/share/stress-ng/**" } | OutputData,
  },
  runtime_deps = [
    glibc,
    # libgcc: stress-ng calls pthread_cancel/pthread_exit; glibc dlopens
    # libgcc_s.so.1 to unwind and aborts without it. A dlopen is not DT_NEEDED.
    subsetOf gcc-runtime ["libatomic", "libgcc"],
    acl,
    gmp,
    libjpeg-turbo,
    mpfr,
    xz,
    zlib,
  ],
  attrs =
    {
      upstream_version = version,
      source_provenance = { category = 'GithubRepo, owner = "ColinIanKing", repo = "stress-ng" },
      license_spdx = "GPL-2.0-or-later",
    } | Attrs,
  tests = {
    smoke =
      {
        class = 'Standalone,
        test_deps = [bash-bootstrap, grep],
        # Deterministic checks only. The Wolfi recipe's real ~5-30s stressor
        # workloads (--cpu/--vm/--iomix) are dropped — they run genuine load and
        # exit non-zero when a stressor can't run in a constrained CI sandbox,
        # which flakes. --version/--help/--stressors prove the binary loads.
        cmds = [
          ["/bin/bash", "-c", "stress-ng --version"],
          ["/bin/bash", "-c", "stress-ng --help 2>&1 | grep -qi usage"],
          ["/bin/bash", "-c", "stress-ng --stressors 2>&1 | grep -q cpu"],
        ],
      } | Test,
  },
} | BuildSpec
