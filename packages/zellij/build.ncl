let { standaloneTest, subsetOf, Attrs, BuildSpec, Local, OutputBin, OutputData, Source, .. } = import "minimal.ncl" in
let base-build = import "../base-build/build.ncl" in
let patch = import "../patch/build.ncl" in
let rust = import "../rust/build.ncl" in
let toolchain = import "../toolchain/build.ncl" in
let llvm = import "../llvm/build.ncl" in
let wasi-libc = import "../wasi-libc/build.ncl" in

let gcc-runtime = import "../gcc-runtime/build.ncl" in
let glibc = import "../glibc/build.ncl" in
let openssl = import "../openssl/build.ncl" in
let curl = import "../curl/build.ncl" in
let pkgconf = import "../pkgconf/build.ncl" in
let sqlite = import "../sqlite/build.ncl" in
let ca-certificates = import "../ca-certificates/build.ncl" in

let version = "0.46.2" in
{
  name = "zellij",
  build_deps = [
    { file = "build.sh" } | Local,
    # OpenSSL 4: drop isahc's `http2` feature (Cargo.toml + the matching
    # Cargo.lock edit cargo would make: libnghttp2-sys goes). With http2 on,
    # curl-sys only links a system libcurl that reports HTTP2, and ours has no
    # nghttp2 (adding it would cycle curl -> nghttp2 -> cmake -> curl), so it
    # compiled its bundled curl 8.4.0, which does not build on OpenSSL 4.
    { file = "openssl-4-no-isahc-http2.patch" } | Local,
    {
      url = "gs://minimal-staging-archives/zellij-org/zellij/v%{version}.tar.gz",
      sha256 = "ddaa85dd6c8e773a1486ab27de85e3b9b87e7f2a068b8e9a9e06d38ee005cd85",
      extract = true,
      strip_prefix = "zellij-%{version}",
    } | Source,
    base-build,
    patch,
    rust,
    toolchain,
    # The built-in plugins are built from source for wasm32-wasip1 (build.sh):
    # clang and wasm-ld, and the C library Rust's std links.
    llvm,
    wasi-libc,
    openssl,
    # OpenSSL 4: build without zellij's default `vendored_curl` feature, so
    # curl-sys links this system libcurl (found through pkgconf) instead of
    # compiling its bundled curl 8.4.0, which reads OpenSSL's now-opaque
    # ASN1_INTEGER and fails on 4.x (see build.sh).
    pkgconf,
    curl,
    # CVE-2026-119375 (RUSTSEC-2026-0459): link this system SQLite (3.54.1, fixed
    # in 3.54.0) instead of the copy rusqlite's `bundled` feature compiles in.
    # libsqlite3-sys 0.38.2 bundles SQLite 3.53.2, and only its bundled
    # build is affected. See build.sh.
    sqlite,
  ],

  runtime_deps = [
    glibc,
    subsetOf gcc-runtime ["libgcc"],
    openssl,
    subsetOf curl ["libs"],
    subsetOf sqlite ["libs"],
    # The system libcurl verifies TLS against /etc/ssl/certs (AGENTS.md trust
    # store rule): bring the store in so HTTPS works in an isolated loadout.
    ca-certificates,
  ],

  cmd = "./build.sh",

  outputs = {
    zellij = { glob = "usr/bin/zellij" } | OutputBin,
    bash_completion = { glob = "usr/share/bash-completion/completions/zellij" } | OutputData,
    fish_completion = { glob = "usr/share/fish/vendor_completions.d/zellij.fish" } | OutputData,
    zsh_completion = { glob = "usr/share/zsh/site-functions/_zellij" } | OutputData,
  },
  attrs =
    {
      upstream_version = version,
      license_spdx = "MIT",
      source_provenance = {
        category = 'GithubRepo,
        owner = "zellij-org",
        repo = "zellij",
      },
      build_cost_multiple = 2,
    } | Attrs,

  tests = {
    smoketest = standaloneTest "/usr/bin/zellij --version",
  },
} | BuildSpec
