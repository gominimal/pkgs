let { standaloneTest, Attrs, BuildSpec, Local, Needs, OutputBin, Source, .. } = import "minimal.ncl" in
let base-build = import "../base-build/build.ncl" in
let go = import "../go/build.ncl" in
let toolchain = import "../toolchain/build.ncl" in
let glibc = import "../glibc/build.ncl" in

let version = "0.167.0" in
# OBI (OpenTelemetry eBPF Instrumentation) is compiled into otelcol-contrib as
# of 0.157.0 — the contrib manifest declares it as a component and replaces it
# with a vendored source tree at `internal/obi-src`. Upstream fetches that at
# build time (scripts/prepare-obi.sh); we pin it here instead so every input
# stays checksummed. MUST be the `go.opentelemetry.io/obi` version that the
# manifest's receiver (`- gomod: go.opentelemetry.io/obi/collector <ver>`)
# requires in its go.mod, which is how upstream's prepare-obi.sh resolves it.
# Since 0.167.0 the receiver is versioned apart from OBI (receiver v0.15.3
# requires obi v1.0.1). It does NOT follow the package version — on a bump,
# this and the sha256 below move together; build.sh fails loudly if they
# disagree.
let obi_version = "v1.0.1" in
{
  name = "otel-collector",
  build_deps = [
    { file = "build.sh" } | Local,
    {
      url = "https://github.com/open-telemetry/opentelemetry-collector-releases/archive/refs/tags/v%{version}.tar.gz",
      sha256 = "ccbfb803d79e2d3d377ca47a61c1b51d2796afb7e04f465d2cc3a5fe847f85eb",
      extract = true,
      strip_prefix = "opentelemetry-collector-releases-%{version}",
    } | Source,
    # Fetched un-extracted: build.sh unpacks it into `internal/obi-src` (the
    # path the manifest's `replaces:` points at). Extracting it here would merge
    # its tree into the source root and collide with the collector checkout.
    {
      url = "https://github.com/open-telemetry/opentelemetry-ebpf-instrumentation/releases/download/%{obi_version}/obi-%{obi_version}-source-generated.tar.gz",
      sha256 = "557d402af2d35b198f10e82b365326e3178943dd275d8d3058cb54b6b79bf63b",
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
    otel-collector = { glob = "usr/bin/otelcol-contrib" } | OutputBin,
  },

  # Both run every package init(); a component whose init panics (asapauth's
  # SermoDigital/jose under go 1.27, see build.sh) fails them.
  tests = {
    version = standaloneTest "/usr/bin/otelcol-contrib --version",
    components = standaloneTest "/usr/bin/otelcol-contrib components",
  },

  attrs =
    {
      upstream_version = version,
      license_spdx = "Apache-2.0",
      source_provenance = {
        category = 'GithubRepo,
        owner = "open-telemetry",
        repo = "opentelemetry-collector-releases",
      },
    } | Attrs,
} | BuildSpec
