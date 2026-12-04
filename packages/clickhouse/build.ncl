let { Attrs, BuildSpec, Local, OutputBin, OutputData, Source, Test, .. } = import "minimal.ncl" in
let base = import "../base/build.ncl" in
let bash-bootstrap = import "../bash-bootstrap/build.ncl" in
let cmake = import "../cmake/build.ncl" in
let coreutils = import "../coreutils/build.ncl" in
let glibc = import "../glibc/build.ncl" in
let grep = import "../grep/build.ncl" in
let llvm-22 = import "../llvm-22/build.ncl" in
let nasm = import "../nasm/build.ncl" in
let ninja = import "../ninja/build.ncl" in
let perl = import "../perl/build.ncl" in

# ClickHouse, built from source with upstream's own release toolchain shape:
# clang/lld 22 (upstream's CI compiler), the hermetic glibc-2.17 sysroot and
# libc++ that ship in its contrib/ submodules, and the release flags of
# ci/jobs/build_clickhouse.py. build.sh lists each deviation and why.
#
# Version: the newest LTS tag, v<version>-lts.
let version = "26.8.54.12" in
let channel = "lts" in
# The commit the tag points at (refs/tags/v26.8.54.12-lts^{}).
let commit = "e082e00958a4ed09ed98e5fd9b127e90d5273a01" in
{
  name = "clickhouse",
  build_deps = [
    { file = "build.sh" } | Local,
    {
      # `git archive`-equivalent tarball of the tag plus its contrib/ submodules
      # (133 of 140, one level, at the commits the tag pins), mirrored to our
      # archive bucket: GitHub's tag archive omits submodules and upstream
      # publishes no full-source tarball. Left out: the five Rust submodules
      # (chdig, corrosion, delta-kernel-rs, rust_vendor, wasmtime; see
      # ENABLE_RUST in build.sh). Kept although not built from source here:
      # contrib/clickstack, upstream's prebuilt ClickStack web UI (a JS bundle),
      # which src/CMakeLists.txt links into dbms unconditionally. Same approach
      # as mono's mirrored `git archive --recurse-submodules` tarball and the
      # charon/kani/verus vendor tarballs. Regenerate with the recipe in the PR
      # that added this package (gominimal/pkgs#1849): built from git objects,
      # sorted entries, mtime 0, uid/gid 0, zstd -19.
      url = "gs://minimal-staging-archives/ClickHouse/ClickHouse/clickhouse-%{version}-src.tar.zst",
      sha256 = "6b0787700d589462854709bcaf04effb27494efa9ab822088b3d4f4dd1498428",
      extract = true,
      strip_prefix = "clickhouse-%{version}",
    } | Source,
    base,
    cmake,
    llvm-22,
    nasm,
    ninja,
    perl, # krb5's compile_et generates its error tables
  ],

  # The binary is linked against the glibc 2.17 sysroot, so it runs on any
  # glibc >= 2.17 and NEEDs only libc/libm/libdl/libpthread/librt (build.sh
  # fails on anything else). libc++ and every contrib library are static.
  runtime_deps = [
    glibc,
  ],

  cmd = "./build.sh",
  build_args = {
    include version,
    include channel,
    include commit,
  },

  outputs = {
    # `clickhouse` plus the clickhouse-{server,client,local} symlinks to it
    # (a multi-call binary that dispatches on argv[0]).
    clickhouse = { glob = "usr/bin/clickhouse*" } | OutputBin,
    licenses = { glob = "usr/share/licenses/clickhouse/**" } | OutputData,
  },

  attrs =
    {
      upstream_version = version,
      # ClickHouse's own code is Apache-2.0. The binary statically links its
      # contrib/ libraries. Most are permissive (BSL-1.0, MIT, BSD-2/3-Clause,
      # Zlib, ICU, Apache-2.0); dual-licensed ones (zstd, xz, rocksdb,
      # liburing) are used under their permissive option. Four are under the LGPL 2.1
      # with no permissive option: libssh, libgsasl, mariadb-connector-c and
      # lemmagen-c. Their
      # corresponding source is the mirrored source tarball above.
      license_spdx = "Apache-2.0 AND LGPL-2.1-or-later",
      # The canonical upstream repo (not the archive mirror the Source fetches
      # from; AGENTS.md treats the two as separate choices).
      source_provenance = {
        category = 'GithubRepo,
        owner = "ClickHouse",
        repo = "ClickHouse",
      },
      # ~6,000 C++ translation units at up to 3.5 GB each, then a single link
      # of a ~500 MB binary: hours of builder time, well above llvm (6).
      build_cost_multiple = 12,
    } | Attrs,

  tests = {
    # Every entry point reports the packaged version: `clickhouse` itself and
    # each argv[0] symlink, so a dropped or mis-pointed symlink fails here.
    version_check =
      {
        class = 'Standalone,
        test_deps = [bash-bootstrap, grep],
        cmds = [
          [
            "/bin/bash",
            "-c",
            m%"
              set -eu
              for b in clickhouse clickhouse-server clickhouse-client clickhouse-local; do
                out=$(/usr/bin/$b --version)
                echo "$b: $out"
                grep -qF '%{version}' <<< "$out"
              done
            "%,
          ],
        ],
      } | Test,

    # clickhouse-local runs real queries in-process (no server). It keeps its
    # temporary state under TMPDIR, so run from a fresh writable directory.
    # The expected values are computed, so a query engine that returns
    # nothing, or the wrong thing, fails.
    local_query =
      {
        class = 'Standalone,
        test_deps = [bash-bootstrap, coreutils],
        cmds = [
          [
            "/bin/bash",
            "-c",
            m%"
              set -eu
              d=$(mktemp -d); cd "$d"; export TMPDIR=$d HOME=$d
              out=$(/usr/bin/clickhouse local --query 'SELECT 1')
              test "$out" = 1
              out=$(/usr/bin/clickhouse-local --query 'SELECT sum(number) FROM numbers(1000)')
              test "$out" = 499500
            "%,
          ],
        ],
      } | Test,
  },
} | BuildSpec
