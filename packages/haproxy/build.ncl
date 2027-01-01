let { subsetOf, Attrs, BuildSpec, Local, OutputBin, Source, Test, .. } = import "minimal.ncl" in
let base-build = import "../base-build/build.ncl" in
let bash-bootstrap = import "../bash-bootstrap/build.ncl" in
let coreutils = import "../coreutils/build.ncl" in
let curl = import "../curl/build.ncl" in
let make = import "../make/build.ncl" in
let toolchain = import "../toolchain/build.ncl" in
let linux_headers = import "../linux_headers/build.ncl" in

let ca-certificates = import "../ca-certificates/build.ncl" in
let gcc-runtime = import "../gcc-runtime/build.ncl" in
let glibc = import "../glibc/build.ncl" in
let libxcrypt = import "../libxcrypt/build.ncl" in
let lua54 = import "../lua54/build.ncl" in
let openssl = import "../openssl/build.ncl" in
let pcre2 = import "../pcre2/build.ncl" in
let zlib = import "../zlib/build.ncl" in

# 3.4 is the current LTS branch. 3.5 (and later odd/non-LTS branches) are
# short-lived stable releases; stay on the LTS line unless there's a reason.
let version = "3.4.9" in
let branch = "3.4" in
{
  name = "haproxy",

  build_deps = [
    { file = "build.sh" } | Local,
    {
      url = "https://www.haproxy.org/download/%{branch}/src/haproxy-%{version}.tar.gz",
      sha256 = "896c55b6029ec2a841617e92a327a335f36a8968e7d51a47eada159673c2f320",
      extract = true,
      strip_prefix = "haproxy-%{version}",
    } | Source,
    base-build,
    make,
    toolchain,
    linux_headers,
    libxcrypt,
    lua54,
    openssl,
    pcre2,
    zlib,
  ],

  runtime_deps = [
    glibc,
    # haproxy preloads libgcc_s at startup (pthread_exit/backtrace) and traps without it.
    subsetOf gcc-runtime ["libgcc"],
    subsetOf libxcrypt ["libs"],
    subsetOf lua54 ["libs"],
    subsetOf openssl ["libssl", "libcrypto"],
    subsetOf pcre2 ["libs"],
    zlib,
    # httpclient (Lua, OCSP updates) verifies against @system-ca, i.e. /etc/ssl/certs.
    ca-certificates,
  ],

  cmd = "./build.sh",
  build_args = { include version },

  outputs = {
    haproxy = { glob = "usr/bin/haproxy" } | OutputBin,
  },

  attrs =
    {
      upstream_version = version,
      license_spdx = "GPL-2.0-or-later",
      repology_project = "haproxy",
      source_provenance = {
        category = 'GithubRepo,
        owner = "haproxy",
        repo = "haproxy",
      },
    } | Attrs,

  tests = {
    # Mutual TLS: the trusted client certificate gets in; none, or another, does not.
    client_cert_required =
      {
        class = 'Standalone,
        test_deps = [bash-bootstrap, coreutils, curl, openssl],
        cmds = [
          [
            "/bin/bash",
            "-c",
            m%"
              set -eu
              refuse() { if "$@"; then echo "accepted but must be refused: $*" >&2; exit 1; fi; }
              # A self-signed certificate is its own CA: "good" is the server's, "other" is not.
              for n in good other; do
                openssl req -x509 -newkey ec -pkeyopt ec_paramgen_curve:P-256 -nodes -days 2 -keyout $n.key -out $n.pem -subj /CN=$n -addext subjectAltName=IP:127.0.0.1 2>/dev/null
              done
              up() {
                for _ in $(seq 100); do (exec 3<>/dev/tcp/127.0.0.1/18447) 2>/dev/null && return; sleep 0.1; done
                echo "nothing listens on 18447" >&2; exit 1
              }
              openssl req -x509 -newkey ec -pkeyopt ec_paramgen_curve:P-256 -nodes -days 2 -keyout client.key -out client.pem -subj /CN=client 2>/dev/null
              cat good.pem good.key > server.pem
              cat > haproxy.cfg <<'CONF'
              defaults
                mode http
                timeout connect 5s
                timeout client 5s
                timeout server 5s
              frontend f
                bind 127.0.0.1:18447 ssl crt server.pem ca-file client.pem verify required
                http-request return status 200 content-type text/plain string hi
              CONF
              haproxy -db -f haproxy.cfg & srv=$!
              trap 'kill $srv' EXIT
              up
              get() { curl -sSf --cacert good.pem "$@" https://127.0.0.1:18447/; }
              test "$(get --cert client.pem --key client.key)" = hi
              refuse get
              refuse get --cert other.pem --key other.key
            "%,
          ],
        ],
      } | Test,
  },
} | BuildSpec
