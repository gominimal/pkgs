let { Attrs, BuildSpec, Local, Needs, OutputBin, OutputData, OutputLib, Source, Test, .. } = import "minimal.ncl" in
let base-build = import "../base-build/build.ncl" in
let bash-bootstrap = import "../bash-bootstrap/build.ncl" in
let coreutils = import "../coreutils/build.ncl" in
let make = import "../make/build.ncl" in
let libpsl = import "../libpsl/build.ncl" in
let openssl = import "../openssl/build.ncl" in
let pkgconf = import "../pkgconf/build.ncl" in
let perl = import "../perl/build.ncl" in
let toolchain = import "../toolchain/build.ncl" in
let zlib = import "../zlib/build.ncl" in
let zstd = import "../zstd/build.ncl" in

let version = "8.24.0" in
{
  name = "curl",
  build_deps = [
    { file = "build.sh" } | Local,
    {
      url = "gs://minimal-staging-archives/curl-%{version}.tar.xz",
      sha256 = "fc2186817a3966cc99567da5d7284bcd5ed0538d654a634f666ebeeeebe4b174",
      extract = true,
      strip_prefix = "curl-%{version}",
    } | Source,
    base-build,
    make,
    perl,
    pkgconf,
    toolchain,
  ],
  runtime_deps = [
    libpsl,
    openssl,
    zlib,
    zstd,
  ],
  needs =
    {
      dns = {},
      internet = {},
    } | Needs,

  cmd = "./build.sh",
  outputs = {
    curl = { glob = "usr/bin/curl" } | OutputBin,
    curl-config = { glob = "usr/bin/curl-config", allow_missing_interpreter = true } | OutputBin,
    wcurl = { glob = "usr/bin/wcurl", allow_missing_interpreter = true } | OutputBin,
    libs = { glob = "usr/lib/libcurl.so*" } | OutputLib,

    ltconfigs = { glob = "usr/lib/libcurl.la" } | OutputData,
    pkgconfigs = { glob = "usr/lib/pkgconfig/**" } | OutputData,

    mans = { glob = "usr/share/man/**" } | OutputData,
    includes = { glob = "usr/include/curl/**" } | OutputData,
  },

  attrs =
    {
      upstream_version = version,
      license_spdx = "curl",
      repology_project = "curl",
      source_provenance = {
        category = 'GithubRepo,
        owner = "curl",
        repo = "curl",
      },
    } | Attrs,

  tests = {
    # The right CA is accepted; another CA or the wrong host name is refused.
    tls_trust =
      {
        class = 'Standalone,
        test_deps = [bash-bootstrap, coreutils, openssl],
        cmds = [
          [
            "/bin/bash",
            "-c",
            m%"
              set -eu
              # A self-signed certificate is its own CA: "good" is the server's, "other" is not.
              for n in good other; do
                openssl req -x509 -newkey ec -pkeyopt ec_paramgen_curve:P-256 -nodes -days 2 -keyout $n.key -out $n.pem -subj /CN=$n -addext subjectAltName=IP:127.0.0.1 2>/dev/null
              done
              up() {
                for _ in $(seq 100); do (exec 3<>/dev/tcp/127.0.0.1/18445) 2>/dev/null && return; sleep 0.1; done
                echo "nothing listens on 18445" >&2; exit 1
              }
              echo hi > hello.txt
              openssl s_server -accept 127.0.0.1:18445 -cert good.pem -key good.key -WWW -quiet & srv=$!
              trap 'kill $srv' EXIT
              up
              test "$(curl -sS --cacert good.pem https://127.0.0.1:18445/hello.txt)" = hi
              # 60: the peer's certificate does not verify.
              rc=0; curl -sS --cacert other.pem https://127.0.0.1:18445/hello.txt || rc=$?; test $rc = 60
              rc=0; curl -sS --cacert good.pem --resolve wrong.test:18445:127.0.0.1 https://wrong.test:18445/hello.txt || rc=$?; test $rc = 60
            "%,
          ],
        ],
      } | Test,
  },
} | BuildSpec
