let { standaloneTest, Attrs, BuildSpec, Local, Needs, OutputBin, Source, Test, .. } = import "minimal.ncl" in
let base-build = import "../base-build/build.ncl" in
let bash-bootstrap = import "../bash-bootstrap/build.ncl" in
let go = import "../go/build.ncl" in
let patch = import "../patch/build.ncl" in
let toolchain = import "../toolchain/build.ncl" in
let glibc = import "../glibc/build.ncl" in

let version = "4.55.1" in
{
  name = "yq",
  build_deps = [
    { file = "build.sh" } | Local,
    {
      url = "https://github.com/mikefarah/yq/archive/refs/tags/v%{version}.tar.gz",
      sha256 = "5b1d6a76c9e2f86dc7b8440605de6416701fcfcd0749ddf98aef5dbd9dd16678",
      extract = true,
      strip_prefix = "yq-%{version}",
    } | Source,
    # CVE-2026-155915: `-o=lua` wrote scalars tagged !!int, !!bool or !!float
    # unquoted, so a document could put Lua code in the output. Upstream
    # 43906459 (mikefarah/yq#3045), merged after 4.55.1.
    { file = "CVE-2026-155915.patch" } | Local,
    base-build,
    go,
    patch,
    toolchain,
  ],

  needs =
    {
      dns = {},
      internet = {},
    } | Needs,

  runtime_deps = [
    glibc,
  ],

  cmd = "./build.sh",
  build_args = {
    include version,
  },

  outputs = {
    yq = { glob = "usr/bin/yq" } | OutputBin,
  },

  attrs =
    {
      upstream_version = version,
      license_spdx = "MIT",
      source_provenance = {
        category = 'GithubRepo,
        owner = "mikefarah",
        repo = "yq",
      },
    } | Attrs,

  tests = {
    smoketest = standaloneTest "/usr/bin/yq --version",

    # From upstream's acceptance test for the fix.
    lua-unsafe-scalar =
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
              echo 'x: !!float 1.5' > ok.yml
              /usr/bin/yq -o=lua . ok.yml || fail "a plain float was refused"
              echo "x: !!float 'print(\"INJECTED\") or 1'" > bad.yml
              if out=$(/usr/bin/yq -o=lua . bad.yml 2>&1); then
                fail "wrote Lua code from a tagged scalar: $out"
              fi
              case $out in
                *security-allow-unsafe-lua-scalars*) ;;
                *) fail "failed for another reason: $out" ;;
              esac
              echo "lua-unsafe-scalar: ok"
            "%
          ],
        ],
      } | Test,
  },
} | BuildSpec
