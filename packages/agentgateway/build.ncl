let { standaloneTest, subsetOf, Attrs, BuildSpec, Local, Needs, OutputBin, Source, .. } = import "minimal.ncl" in
let base-build = import "../base-build/build.ncl" in
let rust = import "../rust/build.ncl" in
let toolchain = import "../toolchain/build.ncl" in
# Cargo builds three C libraries from the crates and links them statically:
# aws-lc (the default crypto provider, via aws-lc-sys, built with cmake),
# jemalloc (tikv-jemalloc-sys, autotools and make) and SQLite (libsqlite3-sys).
let cmake = import "../cmake/build.ncl" in
let make = import "../make/build.ncl" in
let detbuild = import "../detbuild/build.ncl" in

let gcc-runtime = import "../gcc-runtime/build.ncl" in
let glibc = import "../glibc/build.ncl" in
let ca-certificates = import "../ca-certificates/build.ncl" in

let version = "1.8.1" in
{
  name = "agentgateway",

  build_deps = [
    { file = "build.sh" } | Local,
    {
      url = "https://github.com/agentgateway/agentgateway/archive/refs/tags/v%{version}.tar.gz",
      sha256 = "973bc1ab9db8bdad98e376c55e799dcedc12ac6051707fc05ec293bf638b9ca2",
      extract = true,
      strip_prefix = "agentgateway-%{version}",
    } | Source,
    base-build,
    rust,
    toolchain,
    cmake,
    make,
    # Deterministic getrandom/getentropy for the offline build (see build.sh).
    detbuild,
  ],

  runtime_deps = [
    glibc,
    subsetOf gcc-runtime ["libgcc"],
    # Verifies TLS to upstream servers against /etc/ssl/certs at runtime.
    ca-certificates,
  ],

  # Cargo.toml patches five crates to git revisions (GitHub and GitLab), so
  # `cargo fetch` needs the network. The compile itself runs offline.
  needs =
    {
      dns = {},
      internet = {},
    } | Needs,

  cmd = "./build.sh",

  outputs = {
    agentgateway = { glob = "usr/bin/agentgateway" } | OutputBin,
  },

  attrs =
    {
      upstream_version = version,
      license_spdx = "Apache-2.0",
      source_provenance = {
        category = 'GithubRepo,
        owner = "agentgateway",
        repo = "agentgateway",
      },
      build_cost_multiple = 3,
    } | Attrs,

  tests = {
    smoketest = standaloneTest "/usr/bin/agentgateway -V",
  },
} | BuildSpec
