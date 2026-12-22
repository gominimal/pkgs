let { standaloneTest, Attrs, BuildSpec, Local, OutputBin, OutputData, Source, .. } = import "minimal.ncl" in
let base-build = import "../base-build/build.ncl" in
let go = import "../go/build.ncl" in
let make = import "../make/build.ncl" in
let pkgconf = import "../pkgconf/build.ncl" in
let toolchain = import "../toolchain/build.ncl" in

let glibc = import "../glibc/build.ncl" in
let ca-certificates = import "../ca-certificates/build.ncl" in

let version = "1.25.2" in
{
  name = "skopeo",
  build_deps = [
    { file = "build.sh" } | Local,
    {
      url = "gs://minimal-staging-archives/containers/skopeo/v%{version}.tar.gz",
      sha256 = "d2ebe154195934908e2dd8d992bfda5dc554e1f5d8586c49b6a931fd69563d24",
      extract = true,
      strip_prefix = "skopeo-%{version}",
    } | Source,
    base-build,
    go,
    make,
    pkgconf,
    toolchain,
  ],

  runtime_deps = [
    glibc,
    # Verifies TLS against /etc/ssl/certs at runtime; see AGENTS.md "Trust store".
    ca-certificates,
  ],

  cmd = "./build.sh",

  outputs = {
    skopeo = { glob = "usr/bin/skopeo" } | OutputBin,

    bash_completion = { glob = "usr/share/bash-completion/completions/skopeo" } | OutputData,
    fish_completion = { glob = "usr/share/fish/vendor_completions.d/skopeo.fish" } | OutputData,
    zsh_completion = { glob = "usr/share/zsh/site-functions/_skopeo" } | OutputData,
  },
  attrs =
    {
      upstream_version = version,
      license_spdx = "Apache-2.0",
      source_provenance = {
        category = 'GithubRepo,
        owner = "podman-container-tools",
        repo = "skopeo",
      },
      build_cost_multiple = 2,
    } | Attrs,

  tests = {
    smoketest = standaloneTest "/usr/bin/skopeo --version",
  },
} | BuildSpec
