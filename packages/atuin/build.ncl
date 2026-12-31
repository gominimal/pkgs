let { standaloneTest, subsetOf, Attrs, BuildSpec, Local, OutputBin, Source, .. } = import "minimal.ncl" in
let base-build = import "../base-build/build.ncl" in
let rust = import "../rust/build.ncl" in
let toolchain = import "../toolchain/build.ncl" in
# atuin 18.19.0 pulls native-tls: reqwest 0.13.4 takes its default-tls
# feature, and sqlx-core / tokio-tungstenite pull it too, so openssl-sys
# 0.9.117 now has to find a system OpenSSL via pkg-config. 18.17.1 had
# NEITHER crate in its Cargo.lock (0 -> 1 for both, verified against the two
# lockfiles), which is why this bump broke a build that had been fine.
let pkgconf = import "../pkgconf/build.ncl" in
let openssl = import "../openssl/build.ncl" in

let gcc-runtime = import "../gcc-runtime/build.ncl" in
let glibc = import "../glibc/build.ncl" in
let ca-certificates = import "../ca-certificates/build.ncl" in

let version = "18.30.0" in
{
  name = "atuin",
  build_deps = [
    { file = "build.sh" } | Local,
    {
      url = "gs://minimal-staging-archives/atuinsh/atuin/v%{version}.tar.gz",
      sha256 = "53998adfe266f5193b3159467f52360354f6094560eeb0478c892e0ac93cfd52",
      extract = true,
      strip_prefix = "atuin-%{version}",
    } | Source,
    base-build,
    rust,
    toolchain,
    pkgconf,
    openssl,
  ],

  runtime_deps = [
    glibc,
    # Verifies TLS against /etc/ssl/certs at runtime; see AGENTS.md "Trust store".
    ca-certificates,
    subsetOf gcc-runtime ["libgcc", "libstdcpp"],
    # The native-tls switch makes openssl a RUNTIME dep too, not just a build
    # one: the binary dynamically links libssl.so.3 + libcrypto.so.3. The
    # `missing runtime_deps` checker caught it — without this the package
    # builds clean and the shipped binary cannot start.
    openssl,
  ],

  cmd = "./build.sh",

  outputs = {
    atuin = { glob = "usr/bin/atuin" } | OutputBin,
  },
  attrs =
    {
      upstream_version = version,
      license_spdx = "MIT",
      source_provenance = {
        category = 'GithubRepo,
        owner = "atuinsh",
        repo = "atuin",
      },
      build_cost_multiple = 3,
    } | Attrs,

  tests = {
    smoketest = standaloneTest "/usr/bin/atuin --version",
  },
} | BuildSpec
