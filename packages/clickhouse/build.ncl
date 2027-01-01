let { Attrs, BuildSpec, Local, OutputBin, OutputData, Source, Test, .. } = import "minimal.ncl" in
let base-build = import "../base-build/build.ncl" in
let bash-bootstrap = import "../bash-bootstrap/build.ncl" in
let ca-certificates = import "../ca-certificates/build.ncl" in
let cmake = import "../cmake/build.ncl" in
let coreutils = import "../coreutils/build.ncl" in
let glibc = import "../glibc/build.ncl" in
let grep = import "../grep/build.ncl" in
let llvm = import "../llvm/build.ncl" in
let nasm = import "../nasm/build.ncl" in
let ninja = import "../ninja/build.ncl" in
let patch = import "../patch/build.ncl" in
let perl = import "../perl/build.ncl" in
let rust = import "../rust/build.ncl" in
let toolchain = import "../toolchain/build.ncl" in

# ClickHouse, built from source with upstream's own release toolchain shape:
# clang/lld (the default llvm, 23; upstream's CI uses 22), the hermetic glibc-2.17 sysroot and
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
    { file = "chdig-system-trust-store.patch" } | Local,
    {
      # `git archive`-equivalent tarball of the tag plus all 140 of its contrib/
      # submodules (one level, at the commits the tag pins), mirrored to our
      # archive bucket: GitHub's tag archive omits submodules and upstream
      # publishes no full-source tarball. It includes the Rust submodules:
      # rust_vendor (every crate the build's lockfiles name; upstream's own
      # `cargo vendor` of rust/workspace, chdig, delta-kernel-rs and wasmtime),
      # corrosion, delta-kernel-rs, wasmtime and chdig. Kept although not built
      # from source here: contrib/clickstack, upstream's prebuilt ClickStack web
      # UI (a JS bundle), which src/CMakeLists.txt links into dbms
      # unconditionally. Same approach as mono's mirrored
      # `git archive --recurse-submodules` tarball and the charon/kani/verus
      # vendor tarballs. Regenerate with make-source-tarball.sh (next to this
      # file; it runs mktar2.py: git objects, sorted entries, mtime 0, uid/gid
      # 0, zstd -19). Not #1849's recipe, which leaves the Rust submodules out.
      url = "gs://minimal-staging-archives/ClickHouse/ClickHouse/clickhouse-%{version}-src-with-rust.tar.zst",
      sha256 = "a4be032cf0844a5fbd155b2feb843df0a9b3b9f84f5e4a34cb6e1a1eee3b6a30",
      extract = true,
      strip_prefix = "clickhouse-%{version}",
    } | Source,
    base-build,
    cmake,
    llvm,
    nasm,
    ninja,
    patch, # applies chdig-system-trust-store.patch (build.sh)
    perl, # krb5's compile_et generates its error tables
    rust, # stable; see build.sh for why upstream's nightly pin is not needed
    toolchain, # gcc as the linker for Rust build scripts and proc-macros
  ],

  # The binary is linked against the glibc 2.17 sysroot, so it runs on any
  # glibc >= 2.17 and NEEDs only libc/libm/libdl/libpthread/librt (build.sh
  # fails on anything else). libc++ and every contrib library are static.
  runtime_deps = [
    glibc,
    # The client's TLS (clickhouse-client, and the server's outbound
    # connections: S3, URL, remote tables) is the bundled OpenSSL, built with
    # OPENSSLDIR=/etc/ssl (contrib/openssl-cmake), so its default verify paths
    # are /etc/ssl/cert.pem and /etc/ssl/certs: this package's store.
    ca-certificates,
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
    # chdig, the ClickHouse TUI, is another argv[0] alias of the same binary.
    # chdig's TLS is clickhouse-rs's tls-rustls backend (azat-rust/clickhouse-rs
    # 50f683f, src/connecting_stream.rs). Upstream builds its root store from
    # the compiled-in webpki-roots and has no system-store switch, so
    # chdig-system-trust-store.patch (applied by build.sh) makes it read the
    # system store, /etc/ssl/cert.pem from ca-certificates (or $SSL_CERT_FILE),
    # and a root distrusted there is distrusted by chdig too. `ca_certificate`
    # (--url parameter, or caConfig in the client config) still adds a CA.
    chdig = { glob = "usr/bin/chdig" } | OutputBin,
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
      # lemmagen-c. The vendored Rust crates are permissive (MIT, Apache-2.0,
      # BSD, ISC, Zlib, Unicode-3.0, CC0, CDLA-Permissive; dual-licensed ones
      # under their permissive option) except defer-drop and timer (skim's
      # dependencies), which are MPL-2.0 only. Corresponding source for all of
      # them is the mirrored source tarball above.
      license_spdx = "Apache-2.0 AND LGPL-2.1-or-later AND MPL-2.0",
      # The canonical upstream repo (not the archive mirror the Source fetches
      # from; AGENTS.md treats the two as separate choices).
      source_provenance = {
        category = 'GithubRepo,
        owner = "ClickHouse",
        repo = "ClickHouse",
      },
      # ~6,000 C++ translation units at up to 3.5 GB each, then a single link
      # of a 1.2 GB binary (849 MB after the strip): hours of builder time,
      # well above llvm (6).
      build_cost_multiple = 12,
    } | Attrs,

  tests = {
    # `clickhouse` and its server/client/local argv[0] symlinks report the
    # packaged version, so a dropped or mis-pointed one fails here. The chdig
    # aliases are run by rust_features.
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
    # The Rust features actually run, not just link.
    #  * build_options: wasmtime was compiled in, and Delta Lake was not
    #    (build.sh says why).
    #  * PRQL: a PRQL query compiles to SQL and returns computed rows.
    #  * wasmtime: a WebAssembly UDF (upstream's own is_prime test module,
    #    tests/queries/0_stateless/03206_wasm_module_manage.sql) is loaded and
    #    called, and must return exactly the primes below 12.
    #  * chdig: the TUI's argv[0] alias answers --help without a terminal.
    rust_features =
      {
        class = 'Standalone,
        test_deps = [bash-bootstrap, coreutils, grep],
        cmds = [
          [
            "/bin/bash",
            "-c",
            m%"
              set -eu
              d=$(mktemp -d); cd "$d"; export TMPDIR=$d HOME=$d
              ch=/usr/bin/clickhouse
              # A feature that is off reads '' or '0' (or has no row), never '1'.
              out=$($ch local -q "SELECT groupArray((name, value)) FROM (SELECT name, value FROM system.build_options WHERE name IN ('USE_DELTA_KERNEL_RS', 'USE_WASMTIME') ORDER BY name)")
              echo "build_options: $out"
              test "$($ch local -q "SELECT value FROM system.build_options WHERE name = 'USE_WASMTIME'")" = 1
              test "$($ch local -q "SELECT count() FROM system.build_options WHERE name = 'USE_DELTA_KERNEL_RS' AND value = '1'")" = 0
              out=$($ch local -q "SET allow_experimental_prql_dialect = 1; SET dialect = 'prql'; from system.one | derive { a = 2, b = 3 } | select { s = a + b }")
              echo "prql: $out"
              test "$out" = 5
              printf '<clickhouse><allow_experimental_webassembly_udf>1</allow_experimental_webassembly_udf></clickhouse>' > config.xml
              wasm='AGFzbQEAAAABBgFgAX8BfwMCAQAHDAEIaXNfcHJpbWUAAApUAVIBAX8gAEECSQRAQQAPCyAAQQJGBEBBAQ8LIABBAnBBAEYEQEEADwtBAyEBA0ACQCABIABPDQAgACABcEEARgRAQQAPCyABQQJqIQEMAQsLQQEL'
              out=$($ch local --config-file config.xml --path "$d/data" -q "INSERT INTO system.webassembly_modules (name, code) SELECT 'm', base64Decode('$wasm'); CREATE FUNCTION is_prime LANGUAGE WASM ABI ROW_DIRECT FROM 'm' ARGUMENTS (num UInt32) RETURNS UInt32; SELECT groupArray(number) FROM numbers(12) WHERE is_prime(number::UInt32)")
              echo "wasm: $out"
              test "$out" = "[2,3,5,7,11]"
              for b in chdig clickhouse-chdig; do
                /usr/bin/$b --help > chdig.txt 2>&1
                head -5 chdig.txt
                grep -qi 'usage' chdig.txt
              done
            "%,
          ],
        ],
      } | Test,
  },
} | BuildSpec
