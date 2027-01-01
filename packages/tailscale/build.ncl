let { Attrs, BuildSpec, Local, Needs, OutputBin, Source, Test, .. } = import "minimal.ncl" in
let base-build = import "../base-build/build.ncl" in
let bash-bootstrap = import "../bash-bootstrap/build.ncl" in
let coreutils = import "../coreutils/build.ncl" in
let grep = import "../grep/build.ncl" in
let go = import "../go/build.ncl" in
let toolchain = import "../toolchain/build.ncl" in
let glibc = import "../glibc/build.ncl" in
let iproute2 = import "../iproute2/build.ncl" in

let version = "1.106.7" in
{
  name = "tailscale",
  build_deps = [
    { file = "build.sh" } | Local,
    {
      url = "https://github.com/tailscale/tailscale/archive/refs/tags/v%{version}.tar.gz",
      sha256 = "2d94275c1370e6cf1e759fb292ba2b9907cf96de53094b9af19b12ae52abc38e",
      extract = true,
      strip_prefix = "tailscale-%{version}",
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
    iproute2,
    # TODO: add iptables package when available (runtime dep for tailscaled NAT/firewall rules)
  ],

  cmd = "./build.sh",
  build_args = {
    include version,
  },

  outputs = {
    tailscale = { glob = "usr/bin/tailscale" } | OutputBin,
    tailscaled = { glob = "usr/sbin/tailscaled" } | OutputBin,
  },

  attrs =
    {
      upstream_version = version,
      license_spdx = "BSD-3-Clause",
      repology_project = "tailscale",
      source_provenance = {
        category = 'GithubRepo,
        owner = "tailscale",
        repo = "tailscale",
      },
    } | Attrs,

  tests = {
    # The daemon starts, and a node that never logged in has no address.
    logged_out_node =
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
  },
} | BuildSpec
