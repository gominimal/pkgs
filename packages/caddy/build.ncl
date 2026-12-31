let { Attrs, BuildSpec, Local, Needs, OutputBin, Source, Test, .. } = import "minimal.ncl" in
let base-build = import "../base-build/build.ncl" in
let bash-bootstrap = import "../bash-bootstrap/build.ncl" in
let coreutils = import "../coreutils/build.ncl" in
let curl = import "../curl/build.ncl" in
let openssl = import "../openssl/build.ncl" in
let go = import "../go/build.ncl" in
let toolchain = import "../toolchain/build.ncl" in
let glibc = import "../glibc/build.ncl" in

let version = "2.11.9" in
{
  name = "caddy",
  build_deps = [
    { file = "build.sh" } | Local,
    {
      url = "gs://minimal-staging-archives/caddyserver/caddy/v%{version}.tar.gz",
      sha256 = "fefbe1f72b7a7e244f348c20eba377bb1e6964f51594229d2f38c49eaa2aa9a4",
      extract = true,
      strip_prefix = "caddy-%{version}",
    } | Source,
    base-build,
    go,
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
    caddy = { glob = "usr/bin/caddy" } | OutputBin,
  },

  attrs =
    {
      upstream_version = version,
      license_spdx = "Apache-2.0",
      repology_project = "caddy",
      source_provenance = {
        category = 'GithubRepo,
        owner = "caddyserver",
        repo = "caddy",
      },
      build_cost_multiple = 2,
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
                openssl req -x509 -newkey ec -pkeyopt ec_paramgen_curve:P-256 -nodes -days 2 -keyout $n.key -out $n.pem -subj /CN=$n -addext subjectAltName=DNS:caddy.test 2>/dev/null
              done
              up() {
                for _ in $(seq 100); do (exec 3<>/dev/tcp/127.0.0.1/18444) 2>/dev/null && return; sleep 0.1; done
                echo "nothing listens on 18444" >&2; exit 1
              }
              openssl req -x509 -newkey ec -pkeyopt ec_paramgen_curve:P-256 -nodes -days 2 -keyout client.key -out client.pem -subj /CN=client 2>/dev/null
              export HOME="$PWD"
              cat > Caddyfile <<'CONF'
              {
              	admin off
              	auto_https off
              }
              https://caddy.test:18444 {
              	tls good.pem good.key {
              		client_auth {
              			mode require_and_verify
              			trust_pool file client.pem
              		}
              	}
              	respond hi
              }
              CONF
              caddy run --config Caddyfile --adapter caddyfile 2> caddy.log & srv=$!
              trap 'kill $srv' EXIT
              up
              # With client certificates on, Caddy refuses a request whose TLS server name
              # is not its Host, and curl sends no server name for an IP address.
              get() { curl -sSf --resolve caddy.test:18444:127.0.0.1 --cacert good.pem "$@" https://caddy.test:18444/; }
              test "$(get --cert client.pem --key client.key)" = hi
              refuse get
              refuse get --cert other.pem --key other.key
            "%,
          ],
        ],
      } | Test,
  },
} | BuildSpec
