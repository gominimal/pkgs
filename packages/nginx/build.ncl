let { Attrs, BuildSpec, Local, OutputBin, Source, Test, .. } = import "minimal.ncl" in
let bash = import "../bash/build.ncl" in
let coreutils = import "../coreutils/build.ncl" in
let grep = import "../grep/build.ncl" in
let make = import "../make/build.ncl" in
let sed = import "../sed/build.ncl" in
let binutils = import "../binutils/build.ncl" in
let gcc = import "../gcc/build.ncl" in
let linux_headers = import "../linux_headers/build.ncl" in

let glibc = import "../glibc/build.ncl" in
let zlib = import "../zlib/build.ncl" in
let openssl = import "../openssl/build.ncl" in
let pcre2 = import "../pcre2/build.ncl" in

let curl = import "../curl/build.ncl" in
let version = "1.31.11" in
{
  name = "nginx",
  build_deps = [
    { file = "build.sh" } | Local,
    {
      url = "https://nginx.org/download/nginx-%{version}.tar.gz",
      sha256 = "70a9423c0adb82c6092ce2aed7b724c0fb5a50ca15749b1be36f5d76eb19915e",
      extract = true,
      strip_prefix = "nginx-%{version}",
    } | Source,
    bash,
    coreutils,
    grep,
    sed,
    make,
    binutils,
    gcc,
    linux_headers,
    zlib,
    openssl,
    pcre2,
  ],

  runtime_deps = [
    glibc,
    zlib,
    openssl,
    pcre2,
  ],

  cmd = "./build.sh",

  outputs = {
    nginx = { glob = "usr/bin/nginx" } | OutputBin,
  },

  attrs =
    {
      upstream_version = version,
      license_spdx = "BSD-2-Clause",
      repology_project = "nginx",
      source_provenance = {
        category = 'GithubRepo,
        owner = "nginx",
        repo = "nginx",
      },
    } | Attrs,

  tests = {
    # Mutual TLS: the trusted client certificate gets in; none, or another, does not.
    client_cert_required =
      {
        class = 'Standalone,
        test_deps = [bash, coreutils, curl, openssl],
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
                for _ in $(seq 100); do (exec 3<>/dev/tcp/127.0.0.1/18443) 2>/dev/null && return; sleep 0.1; done
                echo "nothing listens on 18443" >&2; exit 1
              }
              openssl req -x509 -newkey ec -pkeyopt ec_paramgen_curve:P-256 -nodes -days 2 -keyout client.key -out client.pem -subj /CN=client 2>/dev/null
              cat > nginx.conf <<'CONF'
              user root;
              daemon off;
              master_process off;
              pid nginx.pid;
              events {}
              http {
                access_log off;
                client_body_temp_path body;
                proxy_temp_path proxy;
                server {
                  listen 127.0.0.1:18443 ssl;
                  ssl_certificate good.pem;
                  ssl_certificate_key good.key;
                  ssl_client_certificate client.pem;
                  ssl_verify_client on;
                  location / { return 200 hi; }
                }
              }
              CONF
              nginx -p "$PWD/" -c nginx.conf -e stderr & srv=$!
              trap 'kill $srv' EXIT
              up
              get() { curl -sSf --cacert good.pem "$@" https://127.0.0.1:18443/; }
              test "$(get --cert client.pem --key client.key)" = hi
              refuse get
              refuse get --cert other.pem --key other.key
            "%,
          ],
        ],
      } | Test,
  },
} | BuildSpec
