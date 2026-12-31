let { Attrs, BuildSpec, Local, OutputBin, OutputData, OutputLib, Source, Test, .. } = import "minimal.ncl" in
let base-build = import "../base-build/build.ncl" in
let bash-bootstrap = import "../bash-bootstrap/build.ncl" in
let coreutils = import "../coreutils/build.ncl" in
let toolchain = import "../toolchain/build.ncl" in
let make = import "../make/build.ncl" in
let cmake = import "../cmake/build.ncl" in
let patch = import "../patch/build.ncl" in

let lcms2 = import "../lcms2/build.ncl" in
let libpng = import "../libpng/build.ncl" in
let glibc = import "../glibc/build.ncl" in

let version = "2.5.4" in
{
  name = "openjpeg",
  build_deps = [
    { file = "build.sh" } | Local,
    {
      url = "https://github.com/uclouvain/openjpeg/archive/v%{version}/openjpeg-%{version}.tar.gz",
      sha256 = "a695fbe19c0165f295a8531b1e4e855cd94d0875d2f88ec4b61080677e27188a",
      extract = true,
      strip_prefix = "openjpeg-%{version}",
    } | Source,
    # Security backports: verbatim upstream commits, not in 2.5.4. Upstream
    # marked the repository unmaintained in July 2026, so there may be no
    # release to drop them for.
    # OSV-2025-219: a file with more tile-parts than its TLM marker lists makes
    # the decoder write past the tile-part index. Upstream commit 91d08b11a727.
    { file = "OSV-2025-219.patch" } | Local,
    # CVE-2026-6192: the encoder's packet table size wraps at 32 bits, so the
    # table is allocated too small. Upstream commit 839936aa33eb.
    { file = "CVE-2026-6192.patch" } | Local,
    base-build,
    toolchain,
    make,
    cmake,
    patch,
  ],
  runtime_deps = [
    lcms2,
    libpng,
    glibc,
  ],

  cmd = "./build.sh",

  outputs = {
    opj_compress = { glob = "usr/bin/opj_compress" } | OutputBin,
    opj_dump = { glob = "usr/bin/opj_dump" } | OutputBin,
    opj_decompress = { glob = "usr/bin/opj_decompress" } | OutputBin,
    libs = { glob = "usr/lib/libopenjp2*.so*" } | OutputLib,

    cmake_data = { glob = "usr/lib/cmake/**/*" } | OutputData,
    pkgconfigs = { glob = "usr/lib/pkgconfig/*.pc" } | OutputData,

    includes = { glob = "usr/include/**" } | OutputData,
  },
  attrs =
    {
      upstream_version = version,
      license_spdx = "BSD-2-Clause",
      source_provenance = {
        category = 'GithubRepo,
        owner = "uclouvain",
        repo = "openjpeg",
      },
    } | Attrs,

  tests = {
    smoketest =
      {
        class = 'Standalone,
        test_deps = [bash-bootstrap, coreutils],
        cmds = [["/bin/bash", "-c", "printf 'P5\\n2 2\\n255\\n\\x00\\x40\\x80\\xff' > /tmp/a.pgm && /usr/bin/opj_compress -n 1 -i /tmp/a.pgm -o /tmp/a.j2k && /usr/bin/opj_decompress -i /tmp/a.j2k -o /tmp/b.pgm && [ \"$(tail -c 4 /tmp/b.pgm | od -An -tx1)\" = \"$(tail -c 4 /tmp/a.pgm | od -An -tx1)\" ]"]],
      } | Test,
  },
} | BuildSpec
