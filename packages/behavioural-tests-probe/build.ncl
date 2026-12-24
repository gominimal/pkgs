let { Attrs, BuildSpec, Local, OutputData, .. } = import "minimal.ncl" in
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
# Throwaway: runs other packages' tests in the test sandbox without rebuilding them.
let run = fun pkg test => std.record.update "test_deps" ([pkg] @ test.test_deps) test in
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
    caddy_client_cert_required = run caddy caddy.tests.client_cert_required,
    cloudflared_ingress_rules = run cloudflared cloudflared.tests.ingress_rules,
    cosign_sign_verify = run cosign cosign.tests.sign_verify,
    curl_tls_trust = run curl curl.tests.tls_trust,
    gnutls_tls_trust = run gnutls gnutls.tests.tls_trust,
    go_tls_trust = run go go.tests.tls_trust,
    haproxy_client_cert_required = run haproxy haproxy.tests.client_cert_required,
    libsodium_tamper_detected = run libsodium libsodium.tests.tamper_detected,
    libssh2_known_hosts = run libssh2 libssh2.tests.known_hosts,
    mkcert_issued_cert_verifies = run mkcert mkcert.tests.issued_cert_verifies,
    nettle_known_answers = run nettle nettle.tests.known_answers,
    nghttp2_client_preface = run nghttp2 nghttp2.tests.client_preface,
    nginx_client_cert_required = run nginx nginx.tests.client_cert_required,
    nss_tls_trust = run nss nss.tests.tls_trust,
    openssh_sign_verify = run openssh openssh.tests.sign_verify,
    perl_digest_and_taint = run perl perl.tests.digest_and_taint,
    skopeo_policy_and_digests = run skopeo skopeo.tests.policy_and_digests,
    socat_tls_trust = run socat socat.tests.tls_trust,
    tailscale_logged_out_node = run tailscale tailscale.tests.logged_out_node,
    wget_tls_trust = run wget wget.tests.tls_trust,
  },
} | BuildSpec
