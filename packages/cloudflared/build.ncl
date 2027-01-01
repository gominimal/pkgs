let { Attrs, BuildSpec, Local, Needs, OutputBin, Source, Test, .. } = import "minimal.ncl" in
let base-build = import "../base-build/build.ncl" in
let bash-bootstrap = import "../bash-bootstrap/build.ncl" in
let coreutils = import "../coreutils/build.ncl" in
let grep = import "../grep/build.ncl" in
let go = import "../go/build.ncl" in
let toolchain = import "../toolchain/build.ncl" in
let glibc = import "../glibc/build.ncl" in

let version = "2026.12.2" in
{
  name = "cloudflared",
  build_deps = [
    { file = "build.sh" } | Local,
    {
      url = "https://github.com/cloudflare/cloudflared/archive/refs/tags/%{version}.tar.gz",
      sha256 = "e3d378cd68010c3f911b9ca33b3b3ea434de21ad5b0863ed5ceecaa311247a4a",
      extract = true,
      strip_prefix = "cloudflared-%{version}",
    } | Source,
    base-build,
    go,
    toolchain,
  ],

  # Go modules are fetched at build time (verified against go.sum): upstream removed
  # vendor/ in TUN-10829 (2026-09-02), first shipped in 2026.9.x.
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
    cloudflared = { glob = "usr/bin/cloudflared" } | OutputBin,
  },

  attrs =
    {
      upstream_version = version,
      license_spdx = "Apache-2.0",
      repology_project = "cloudflared",
      source_provenance = {
        category = 'GithubRepo,
        owner = "cloudflare",
        repo = "cloudflared",
      },
    } | Attrs,

  tests = {
    # Requests match the intended rule, and a config without a catch-all is refused.
    ingress_rules =
      {
        class = 'Standalone,
        test_deps = [bash-bootstrap, coreutils, grep],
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
  },
} | BuildSpec
