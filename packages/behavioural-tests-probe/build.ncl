let { Attrs, BuildSpec, Local, OutputData, Test, .. } = import "minimal.ncl" in
let base = import "../base/build.ncl" in
let bash = import "../bash/build.ncl" in
let bash-bootstrap = import "../bash-bootstrap/build.ncl" in
let caddy = import "../caddy/build.ncl" in
let cloudflared = import "../cloudflared/build.ncl" in
let coreutils = import "../coreutils/build.ncl" in
let cosign = import "../cosign/build.ncl" in
let curl = import "../curl/build.ncl" in
let diffutils = import "../diffutils/build.ncl" in
let gnutls = import "../gnutls/build.ncl" in
let go = import "../go/build.ncl" in
let grep = import "../grep/build.ncl" in
let haproxy = import "../haproxy/build.ncl" in
let libsodium = import "../libsodium/build.ncl" in
let libssh2 = import "../libssh2/build.ncl" in
let mkcert = import "../mkcert/build.ncl" in
let nettle = import "../nettle/build.ncl" in
let nghttp2 = import "../nghttp2/build.ncl" in
let nginx = import "../nginx/build.ncl" in
let nss = import "../nss/build.ncl" in
let openssh = import "../openssh/build.ncl" in
let openssl = import "../openssl/build.ncl" in
let perl = import "../perl/build.ncl" in
let sed = import "../sed/build.ncl" in
let skopeo = import "../skopeo/build.ncl" in
let socat = import "../socat/build.ncl" in
let tailscale = import "../tailscale/build.ncl" in
let toolchain = import "../toolchain/build.ncl" in
let wget = import "../wget/build.ncl" in
# Throwaway: other packages' tests, copied, to run in the test sandbox without rebuilding them.
{
  name = "behavioural-tests-probe",
  build_deps = [
    { file = "build.sh" } | Local,
    base,
    bash,
    bash-bootstrap,
    caddy,
    cloudflared,
    coreutils,
    cosign,
    curl,
    diffutils,
    gnutls,
    go,
    grep,
    haproxy,
    libsodium,
    libssh2,
    mkcert,
    nettle,
    nghttp2,
    nginx,
    nss,
    openssh,
    openssl,
    perl,
    sed,
    skopeo,
    socat,
    tailscale,
    toolchain,
    wget,
  ],
  runtime_deps = [],
  cmd = "./build.sh",
  outputs = {
    data = { glob = "usr/share/behavioural-tests-probe/**" } | OutputData,
  },
  attrs =
    {
      upstream_version = "1",
      license_spdx = "Apache-2.0",
    } | Attrs,
  tests = {
    caddy_client_cert_required =
      {
        class = 'Standalone,
        test_deps = [caddy, bash-bootstrap, coreutils, curl, openssl],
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
    cloudflared_ingress_rules =
      {
        class = 'Standalone,
        test_deps = [cloudflared, bash-bootstrap, coreutils, grep],
        cmds = [
          [
            "/bin/bash",
            "-c",
            m%"
              set -eu
              refuse() { if "$@"; then echo "accepted but must be refused: $*" >&2; exit 1; fi; }
              export HOME="$PWD"
              cat > ok.yml <<'CONF'
              ingress:
                - hostname: app.example.com
                  service: http://127.0.0.1:8001
                - service: http_status:404
              CONF
              # No catch-all rule: requests for other hosts would have no defined answer.
              cat > open.yml <<'CONF'
              ingress:
                - hostname: app.example.com
                  service: http://127.0.0.1:8001
              CONF
              cf() { cloudflared tunnel --config "$1" ingress "${@:2}"; }
              cf ok.yml validate
              cf ok.yml rule https://app.example.com/ | grep 'http://127.0.0.1:8001' > /dev/null
              cf ok.yml rule https://other.example.com/ | grep 'http_status:404' > /dev/null
              refuse cf open.yml validate
            "%,
          ],
        ],
      } | Test,
    cosign_sign_verify =
      {
        class = 'Standalone,
        test_deps = [cosign, bash-bootstrap, coreutils],
        cmds = [
          [
            "/bin/bash",
            "-c",
            m%"
              set -eu
              refuse() { if "$@"; then echo "accepted but must be refused: $*" >&2; exit 1; fi; }
              export HOME="$PWD" COSIGN_PASSWORD=test
              cosign generate-key-pair 2>/dev/null
              mkdir other; (cd other && cosign generate-key-pair 2>/dev/null)
              echo payload > blob
              cosign sign-blob --yes --key cosign.key --use-signing-config=false --tlog-upload=false --bundle blob.bundle blob > /dev/null
              verify() { cosign verify-blob --key "$1" --private-infrastructure --bundle blob.bundle "$2"; }
              verify cosign.pub blob
              echo tampered > bad
              refuse verify cosign.pub bad
              refuse verify other/cosign.pub blob
            "%,
          ],
        ],
      } | Test,
    curl_tls_trust =
      {
        class = 'Standalone,
        test_deps = [curl, bash-bootstrap, coreutils, openssl],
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
    gnutls_tls_trust =
      {
        class = 'Standalone,
        test_deps = [gnutls, bash-bootstrap, coreutils, grep],
        cmds = [
          [
            "/bin/bash",
            "-c",
            m%"
              set -eu
              exec 3>&2
              # Reports on 3, so a caller can redirect the refused command's own output.
              refuse() { if "$@"; then echo "accepted but must be refused: $*" >&3; exit 1; fi; }
              printf 'cn=ca\nca\ncert_signing_key\nexpiration_days=2\n' > ca.tmpl
              printf 'cn=leaf\nip_address=127.0.0.1\ntls_www_server\nsigning_key\nexpiration_days=2\n' > leaf.tmpl
              for k in ca other leaf; do certtool --generate-privkey --key-type=ecdsa --outfile $k.key 2>/dev/null; done
              for k in ca other; do certtool --generate-self-signed --load-privkey $k.key --template ca.tmpl --outfile $k.pem 2>/dev/null; done
              certtool --generate-certificate --load-privkey leaf.key --load-ca-certificate ca.pem --load-ca-privkey ca.key --template leaf.tmpl --outfile leaf.pem 2>/dev/null
              gnutls-serv --quiet --http --port 18446 --x509certfile leaf.pem --x509keyfile leaf.key & srv=$!
              trap 'kill $srv' EXIT
              for _ in $(seq 100); do (exec 3<>/dev/tcp/127.0.0.1/18446) 2>/dev/null && break; sleep 0.1; done
              gnutls-cli --x509cafile ca.pem -p 18446 127.0.0.1 < /dev/null > ok.log
              grep -q 'certificate is trusted' ok.log
              refuse gnutls-cli --x509cafile other.pem -p 18446 127.0.0.1 < /dev/null > bad.log 2>&1
              grep -q 'issuer is unknown' bad.log
            "%,
          ],
        ],
      } | Test,
    go_tls_trust =
      {
        class = 'Standalone,
        test_deps = [go, bash-bootstrap, coreutils],
        cmds = [
          [
            "/bin/bash",
            "-c",
            m%"
              set -eu
              export HOME="$PWD" GOCACHE="$PWD/cache" GOTMPDIR="$PWD" GOPATH="$PWD/gopath" CGO_ENABLED=0 GOTOOLCHAIN=local
              cat > main.go <<'GO'
              package main

              import (
              	"crypto/tls"
              	"crypto/x509"
              	"errors"
              	"log"
              	"net/http"
              	"net/http/httptest"
              )

              func get(url string, cfg *tls.Config) error {
              	c := http.Client{Transport: &http.Transport{TLSClientConfig: cfg}}
              	r, err := c.Get(url)
              	if err == nil {
              		r.Body.Close()
              	}
              	return err
              }

              func main() {
              	s := httptest.NewTLSServer(http.NotFoundHandler())
              	defer s.Close()
              	roots := x509.NewCertPool()
              	roots.AddCert(s.Certificate())
              	if err := get(s.URL, &tls.Config{RootCAs: roots}); err != nil {
              		log.Fatal("trusted certificate refused: ", err)
              	}
              	var unknown x509.UnknownAuthorityError
              	if err := get(s.URL, &tls.Config{RootCAs: x509.NewCertPool()}); !errors.As(err, &unknown) {
              		log.Fatal("untrusted certificate: ", err)
              	}
              	var host x509.HostnameError
              	if err := get(s.URL, &tls.Config{RootCAs: roots, ServerName: "wrong.test"}); !errors.As(err, &host) {
              		log.Fatal("wrong host name: ", err)
              	}
              }
              GO
              go run main.go
            "%,
          ],
        ],
      } | Test,
    haproxy_client_cert_required =
      {
        class = 'Standalone,
        test_deps = [haproxy, bash-bootstrap, coreutils, curl, openssl],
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
    libsodium_tamper_detected =
      {
        class = 'Standalone,
        test_deps = [libsodium, bash-bootstrap, coreutils, toolchain],
        cmds = [
          [
            "/bin/bash",
            "-c",
            m%"
              set -eu
              cat > test.c <<'C'
              #include <sodium.h>
              #include <string.h>

              int main(void) {
                unsigned char key[crypto_secretbox_KEYBYTES], nonce[crypto_secretbox_NONCEBYTES];
                unsigned char msg[] = "payload", out[sizeof msg], box[sizeof msg + crypto_secretbox_MACBYTES];
                unsigned char pk[crypto_sign_PUBLICKEYBYTES], sk[crypto_sign_SECRETKEYBYTES], sig[crypto_sign_BYTES];
                if (sodium_init() < 0) return 1;
                crypto_secretbox_keygen(key);
                randombytes_buf(nonce, sizeof nonce);
                crypto_secretbox_easy(box, msg, sizeof msg, nonce, key);
                if (crypto_secretbox_open_easy(out, box, sizeof box, nonce, key) || memcmp(out, msg, sizeof msg)) return 2;
                box[0] ^= 1;
                if (!crypto_secretbox_open_easy(out, box, sizeof box, nonce, key)) return 3;
                crypto_sign_keypair(pk, sk);
                crypto_sign_detached(sig, NULL, msg, sizeof msg, sk);
                if (crypto_sign_verify_detached(sig, msg, sizeof msg, pk)) return 4;
                msg[0] ^= 1;
                if (!crypto_sign_verify_detached(sig, msg, sizeof msg, pk)) return 5;
                return 0;
              }
              C
              gcc test.c -lsodium -o test
              ./test
            "%,
          ],
        ],
      } | Test,
    libssh2_known_hosts =
      {
        class = 'Standalone,
        test_deps = [libssh2, bash-bootstrap, coreutils, toolchain],
        cmds = [
          [
            "/bin/bash",
            "-c",
            m%"
              set -eu
              cat > test.c <<'C'
              #include <libssh2.h>
              #include <string.h>

              #define KEY_A "AAAAC3NzaC1lZDI1NTE5AAAAIAEBAQEBAQEBAQEBAQEBAQEBAQEBAQEBAQEBAQEBAQEB"
              #define KEY_B "AAAAC3NzaC1lZDI1NTE5AAAAIAICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgIC"

              static int check(LIBSSH2_KNOWNHOSTS *hosts, const char *host, const char *key) {
                struct libssh2_knownhost *found;
                return libssh2_knownhost_check(hosts, host, key, strlen(key),
                  LIBSSH2_KNOWNHOST_TYPE_PLAIN | LIBSSH2_KNOWNHOST_KEYENC_BASE64, &found);
              }

              int main(void) {
                const char *line = "server.test ssh-ed25519 " KEY_A;
                if (libssh2_init(0)) return 1;
                LIBSSH2_SESSION *session = libssh2_session_init();
                LIBSSH2_KNOWNHOSTS *hosts = libssh2_knownhost_init(session);
                if (libssh2_knownhost_readline(hosts, line, strlen(line), LIBSSH2_KNOWNHOST_FILE_OPENSSH)) return 2;
                if (check(hosts, "server.test", KEY_A) != LIBSSH2_KNOWNHOST_CHECK_MATCH) return 3;
                if (check(hosts, "server.test", KEY_B) != LIBSSH2_KNOWNHOST_CHECK_MISMATCH) return 4;
                if (check(hosts, "other.test", KEY_A) != LIBSSH2_KNOWNHOST_CHECK_NOTFOUND) return 5;
                return 0;
              }
              C
              gcc test.c -lssh2 -o test
              ./test
            "%,
          ],
        ],
      } | Test,
    mkcert_issued_cert_verifies =
      {
        class = 'Standalone,
        test_deps = [mkcert, bash-bootstrap, coreutils, openssl],
        cmds = [
          [
            "/bin/bash",
            "-c",
            m%"
              set -eu
              refuse() { if "$@"; then echo "accepted but must be refused: $*" >&2; exit 1; fi; }
              export HOME="$PWD" TRUST_STORES=none
              mkdir a b
              CAROOT=$PWD/a mkcert -cert-file leaf.pem -key-file leaf.key 127.0.0.1
              CAROOT=$PWD/b mkcert -cert-file b.pem -key-file b.key 127.0.0.1
              verify() { openssl verify -no-CApath -no-CAstore -CAfile "$1" -purpose sslserver -verify_ip "$2" leaf.pem; }
              verify a/rootCA.pem 127.0.0.1
              refuse verify b/rootCA.pem 127.0.0.1
              refuse verify a/rootCA.pem 127.0.0.2
            "%,
          ],
        ],
      } | Test,
    nettle_known_answers =
      {
        class = 'Standalone,
        test_deps = [nettle, bash-bootstrap, coreutils],
        cmds = [
          [
            "/bin/bash",
            "-c",
            m%"
              set -eu
              refuse() { if "$@"; then echo "accepted but must be refused: $*" >&2; exit 1; fi; }
              has() { case "$1" in *"$2"*) ;; *) echo "got $1, not $2" >&2; return 1 ;; esac; }
              sha256() { printf %s "$1" | nettle-hash -a sha256 | tr -d ' \n'; }
              pbkdf2() { printf %s "$1" | nettle-pbkdf2 -i 1 -l 32 salt | tr -d ' \n'; }
              # FIPS 180-2 "abc", and the PBKDF2-HMAC-SHA256 vector of RFC 7914 section 11.
              abc=ba7816bf8f01cfea414140de5dae2223b00361a396177a9cb410ff61f20015ad
              passwd=55ac046e56e3089fec1691c22544b605f94185216dde0465e68b9d57c20dacbc
              has "$(sha256 abc)" $abc
              has "$(pbkdf2 passwd)" $passwd
              # A changed input gives another answer.
              refuse has "$(sha256 abd)" $abc
              refuse has "$(pbkdf2 passwe)" $passwd
            "%,
          ],
        ],
      } | Test,
    nghttp2_client_preface =
      {
        class = 'Standalone,
        test_deps = [nghttp2, bash-bootstrap, coreutils, toolchain],
        cmds = [
          [
            "/bin/bash",
            "-c",
            m%"
              set -eu
              cat > test.c <<'C'
              #include <nghttp2/nghttp2.h>
              #include <string.h>

              static int on_frame(nghttp2_session *session, const nghttp2_frame *frame, void *settings) {
                (void)session;
                if (frame->hd.type == NGHTTP2_SETTINGS) *(int *)settings = 1;
                return 0;
              }

              /* mem_recv2 also returns len for input it answers with GOAWAY, so note the SETTINGS frame. */
              static nghttp2_ssize feed(const uint8_t *data, size_t len, int *settings) {
                nghttp2_session_callbacks *cb;
                nghttp2_session *server;
                nghttp2_session_callbacks_new(&cb);
                nghttp2_session_callbacks_set_on_frame_recv_callback(cb, on_frame);
                *settings = 0;
                nghttp2_session_server_new(&server, cb, settings);
                return nghttp2_session_mem_recv2(server, data, len);
              }

              int main(void) {
                nghttp2_session_callbacks *cb;
                nghttp2_session *client;
                const uint8_t *out;
                uint8_t buf[256];
                int settings;
                nghttp2_session_callbacks_new(&cb);
                nghttp2_session_client_new(&client, cb, NULL);
                nghttp2_submit_settings(client, NGHTTP2_FLAG_NONE, NULL, 0);
                /* The client preface: the 24-byte magic, then a SETTINGS frame. */
                nghttp2_ssize len = nghttp2_session_mem_send2(client, &out);
                if (len < 24 || len > 200) return 1;
                memcpy(buf, out, len);
                nghttp2_ssize more = nghttp2_session_mem_send2(client, &out);
                if (more < 0 || more > 56) return 2;
                memcpy(buf + len, out, more);
                len += more;
                if (feed(buf, len, &settings) != len || !settings) return 3;
                buf[0] ^= 1;
                if (feed(buf, len, &settings) != NGHTTP2_ERR_BAD_CLIENT_MAGIC || settings) return 4;
                return 0;
              }
              C
              gcc test.c -lnghttp2 -o test
              ./test
            "%,
          ],
        ],
      } | Test,
    nginx_client_cert_required =
      {
        class = 'Standalone,
        test_deps = [nginx, bash, coreutils, curl, openssl],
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
                for _ in $(seq 100); do (exec 3<>/dev/tcp/127.0.0.1/18448) 2>/dev/null && return; sleep 0.1; done
                echo "nothing listens on 18448" >&2; exit 1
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
                  listen 127.0.0.1:18448 ssl;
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
              get() { curl -sSf --cacert good.pem "$@" https://127.0.0.1:18448/; }
              test "$(get --cert client.pem --key client.key)" = hi
              refuse get
              refuse get --cert other.pem --key other.key
            "%,
          ],
        ],
      } | Test,
    nss_tls_trust =
      {
        class = 'Standalone,
        test_deps = [nss, bash-bootstrap, coreutils],
        cmds = [
          [
            "/bin/bash",
            "-c",
            m%"
              set -eu
              refuse() { if "$@"; then echo "accepted but must be refused: $*" >&2; exit 1; fi; }
              mkdir db
              certutil -N -d sql:db --empty-password
              head -c 64 /dev/urandom > noise
              gen() { certutil -S -d sql:db -z noise -k ec -q nistp256 -v 12 "$@"; }
              printf 'y\n\nn\n' | gen -n ca -s CN=ca -x -t C,, -m 1 -2 > /dev/null
              gen -n leaf -s CN=leaf -c ca -t ,, -m 2
              # Usage V: a TLS server certificate.
              certutil -V -d sql:db -n leaf -u V
              certutil -M -d sql:db -n ca -t ,,
              refuse certutil -V -d sql:db -n leaf -u V
            "%,
          ],
        ],
      } | Test,
    openssh_sign_verify =
      {
        class = 'Standalone,
        test_deps = [openssh, bash-bootstrap, coreutils],
        cmds = [
          [
            "/bin/bash",
            "-c",
            m%"
              set -eu
              refuse() { if "$@"; then echo "accepted but must be refused: $*" >&2; exit 1; fi; }
              for k in id other; do ssh-keygen -q -t ed25519 -N '' -C '' -f $k; done
              echo "me $(cat id.pub)" > allowed
              echo "me $(cat other.pub)" > allowed-other
              echo payload > msg; echo tampered > bad
              ssh-keygen -q -Y sign -f id -n file msg
              verify() { ssh-keygen -Y verify -f "$1" -I me -n "$2" -s msg.sig < "$3"; }
              verify allowed file msg
              refuse verify allowed file bad
              refuse verify allowed-other file msg
              refuse verify allowed email msg
            "%,
          ],
        ],
      } | Test,
    perl_digest_and_taint =
      {
        class = 'Standalone,
        test_deps = [perl, bash-bootstrap, coreutils, grep],
        cmds = [
          [
            "/bin/bash",
            "-c",
            m%"
              set -eu
              exec 3>&2
              # Reports on 3, so a caller can redirect the refused command's own output.
              refuse() { if "$@"; then echo "accepted but must be refused: $*" >&3; exit 1; fi; }
              perl -MDigest::SHA=sha256_hex -e 'exit(sha256_hex("abc") ne "ba7816bf8f01cfea414140de5dae2223b00361a396177a9cb410ff61f20015ad")'
              # Taint mode: data from outside must be checked before it names a file to write.
              refuse perl -T -e 'open(my $f, ">", $ARGV[0]) or die $!' tainted 2> taint.log
              grep -q 'Insecure dependency' taint.log
              test ! -e tainted
              perl -T -e '$ARGV[0] =~ /^(\w+)$/ or die; open(my $f, ">", $1) or die $!' checked
              test -e checked
            "%,
          ],
        ],
      } | Test,
    skopeo_policy_and_digests =
      {
        class = 'Standalone,
        test_deps = [skopeo, bash-bootstrap, coreutils, diffutils, grep, sed],
        cmds = [
          [
            "/bin/bash",
            "-c",
            m%"
              set -eu
              exec 3>&2
              # Reports on 3, so a caller can redirect the refused command's own output.
              refuse() { if "$@"; then echo "accepted but must be refused: $*" >&3; exit 1; fi; }
              mkdir src
              printf '{"architecture":"amd64","os":"linux","config":{},"rootfs":{"type":"layers","diff_ids":[]}}' > config
              d=$(sha256sum config | cut -d' ' -f1)
              cp config src/$d
              printf 'Directory Transport Version: 1.1\n' > src/version
              printf '{"schemaVersion":2,"mediaType":"application/vnd.oci.image.manifest.v1+json","config":{"mediaType":"application/vnd.oci.image.config.v1+json","digest":"sha256:%s","size":%s},"layers":[]}' "$d" "$(wc -c < config | tr -d ' ')" > src/manifest.json
              echo '{"default":[{"type":"insecureAcceptAnything"}]}' > accept.json
              echo '{"default":[{"type":"reject"}]}' > reject.json
              copy() { skopeo --tmpdir "$PWD" --policy "$1" copy "dir:$2" "dir:$3"; }
              copy accept.json src out
              cmp src/$d out/$d
              refuse copy reject.json src out-rejected 2> reject.log
              grep -q 'rejected by policy' reject.log
              # Same size, other bytes: the blob no longer has the digest the manifest names.
              cp -r src tampered
              sed 's/amd64/arm64/' config > tampered/$d
              refuse copy accept.json tampered out-tampered 2> tampered.log
              grep -q 'does not match expected' tampered.log
            "%,
          ],
        ],
      } | Test,
    socat_tls_trust =
      {
        class = 'Standalone,
        test_deps = [socat, bash-bootstrap, coreutils, grep, openssl],
        cmds = [
          [
            "/bin/bash",
            "-c",
            m%"
              set -eu
              exec 3>&2
              # Reports on 3, so a caller can redirect the refused command's own output.
              refuse() { if "$@"; then echo "accepted but must be refused: $*" >&3; exit 1; fi; }
              # A self-signed certificate is its own CA: "good" is the server's, "other" is not.
              for n in good other; do
                openssl req -x509 -newkey ec -pkeyopt ec_paramgen_curve:P-256 -nodes -days 2 -keyout $n.key -out $n.pem -subj /CN=$n -addext subjectAltName=IP:127.0.0.1 2>/dev/null
              done
              up() {
                for _ in $(seq 100); do (exec 3<>/dev/tcp/127.0.0.1/18449) 2>/dev/null && return; sleep 0.1; done
                echo "nothing listens on 18449" >&2; exit 1
              }
              socat OPENSSL-LISTEN:18449,bind=127.0.0.1,reuseaddr,fork,cert=good.pem,key=good.key,verify=0 SYSTEM:'echo hi' 2>/dev/null & srv=$!
              trap 'kill $srv' EXIT
              up
              test "$(socat -u OPENSSL:127.0.0.1:18449,cafile=good.pem STDOUT)" = hi
              refuse socat -u OPENSSL:127.0.0.1:18449,cafile=other.pem STDOUT > bad.out 2> bad.log
              test ! -s bad.out
              grep -qi 'certificate verify failed' bad.log
            "%,
          ],
        ],
      } | Test,
    tailscale_logged_out_node =
      {
        class = 'Standalone,
        test_deps = [tailscale, bash-bootstrap, coreutils, grep],
        cmds = [
          [
            "/bin/bash",
            "-c",
            m%"
              set -eu
              refuse() { if "$@"; then echo "accepted but must be refused: $*" >&2; exit 1; fi; }
              export HOME="$PWD"
              tailscaled --tun=userspace-networking --state=mem: --statedir="$PWD" --socket="$PWD/ts.sock" --port=0 --no-logs-no-support 2> tailscaled.log & srv=$!
              trap 'kill $srv' EXIT
              ts() { tailscale --socket="$PWD/ts.sock" "$@"; }
              # A node nobody has logged in: no address, and nothing is reachable through it.
              for _ in $(seq 100); do ts status --json > status.json 2>/dev/null && grep -q '"BackendState": "NeedsLogin"' status.json && break; sleep 0.1; done
              grep -q '"BackendState": "NeedsLogin"' status.json
              refuse ts ip
            "%,
          ],
        ],
      } | Test,
    wget_tls_trust =
      {
        class = 'Standalone,
        test_deps = [wget, bash-bootstrap, coreutils, openssl],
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
                for _ in $(seq 100); do (exec 3<>/dev/tcp/127.0.0.1/18450) 2>/dev/null && return; sleep 0.1; done
                echo "nothing listens on 18450" >&2; exit 1
              }
              echo hi > hello.txt
              openssl s_server -accept 127.0.0.1:18450 -cert good.pem -key good.key -WWW -quiet & srv=$!
              trap 'kill $srv' EXIT
              up
              test "$(wget -qO- --ca-certificate=good.pem https://127.0.0.1:18450/hello.txt)" = hi
              # 5: SSL verification failure.
              rc=0; wget -qO- --ca-certificate=other.pem https://127.0.0.1:18450/hello.txt || rc=$?; test $rc = 5
            "%,
          ],
        ],
      } | Test,
  },
} | BuildSpec
