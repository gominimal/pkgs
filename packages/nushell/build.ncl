let { standaloneTest, subsetOf, Attrs, BuildSpec, Local, OutputBin, Source, Test, .. } = import "minimal.ncl" in
let base = import "../base/build.ncl" in
let bash-bootstrap = import "../bash-bootstrap/build.ncl" in
let detbuild = import "../detbuild/build.ncl" in
let patch = import "../patch/build.ncl" in
let rust = import "../rust/build.ncl" in
let toolchain = import "../toolchain/build.ncl" in

let gcc-runtime = import "../gcc-runtime/build.ncl" in
let glibc = import "../glibc/build.ncl" in
let zlib = import "../zlib/build.ncl" in
let openssl = import "../openssl/build.ncl" in

let version = "0.118.0" in
{
  name = "nushell",
  build_deps = [
    { file = "build.sh" } | Local,
    {
      url = "gs://minimal-staging-archives/nushell/nushell/%{version}.tar.gz",
      sha256 = "0f9513a044e75503b6b34302f12812886d95d260febd4e0c2bbff0060bfb544b",
      extract = true,
      strip_prefix = "nushell-%{version}",
    } | Source,
    # CVE-2026-160827, CVE-2026-160828: `into sqlite` and `stor update` put
    # record keys into SQL unquoted. Upstream ff2047e4 (nushell/nushell#20113),
    # merged after 0.118.0.
    { file = "sqlite-identifiers.patch" } | Local,
    base,
    detbuild,
    patch,
    rust,
    toolchain,
    openssl,
  ],

  runtime_deps = [
    glibc,
    subsetOf gcc-runtime ["libgcc"],
    openssl,
    zlib, # usr/bin/nu NEEDs libz.so.1
  ],

  cmd = "./build.sh",

  outputs = {
    nu = { glob = "usr/bin/nu" } | OutputBin,
  },
  attrs =
    {
      upstream_version = version,
      license_spdx = "MIT",
      source_provenance = {
        category = 'GithubRepo,
        owner = "nushell",
        repo = "nushell",
      },
      build_cost_multiple = 2,
    } | Attrs,

  tests = {
    smoketest = standaloneTest "/usr/bin/nu --version",

    # CVE-2026-160828: a record key must name one column. Unquoted, the second
    # update's key became `SET b = 9, a = ?1` and changed both columns.
    stor-update-key =
      {
        class = 'Standalone,
        test_deps = [bash-bootstrap],
        cmds = [
          [
            "/usr/bin/bash",
            "-c",
            m%"
              set -u
              fail() { echo "FAIL: $*" >&2; exit 1; }
              setup='stor create -t t -c {a: int, b: int} | ignore; stor insert -t t -d {a: 1, b: 2} | ignore;'
              show='stor open | query db "SELECT a, b FROM t" | to nuon'

              out=$(/usr/bin/nu -n -c "$setup stor update -t t -u {a: 5} | ignore; $show" 2>&1) ||
                fail "a plain update failed: $out"
              case $out in *5*2*) ;; *) fail "a plain update gave: $out" ;; esac

              if out=$(/usr/bin/nu -n -c "$setup stor update -t t -u {'b = 9, a': 5} | ignore; $show" 2>&1); then
                fail "a record key was run as SQL: $out"
              fi
              case $out in
                *"no such column"*) ;;
                *) fail "failed for another reason: $out" ;;
              esac
              echo "stor-update-key: ok"
            "%
          ],
        ],
      } | Test,

    # CVE-2026-160827: the same for `into sqlite`. It wrapped keys in backticks
    # without escaping, so a backtick in the key ended the quoted name early.
    into-sqlite-key =
      {
        class = 'Standalone,
        test_deps = [bash-bootstrap],
        cmds = [
          [
            "/usr/bin/bash",
            "-c",
            m%"
              set -u
              fail() { echo "FAIL: $*" >&2; exit 1; }
              out=$(/usr/bin/nu -n -c '
                [{"a`b": 7}] | into sqlite /tmp/keys.db -t t
                open /tmp/keys.db | query db "SELECT * FROM t" | to json -r
              ' 2>&1) || fail "into sqlite failed: $out"
              [ "$out" = '[{"a`b":7}]' ] || fail "the key is not one column name: $out"
              echo "into-sqlite-key: ok"
            "%
          ],
        ],
      } | Test,
  },
} | BuildSpec
