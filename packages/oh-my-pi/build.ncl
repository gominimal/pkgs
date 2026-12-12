let { standaloneTest, subsetOf, Attrs, BuildSpec, Local, Needs, OutputBin, OutputData, Source, Test, .. } = import "minimal.ncl" in
let base = import "../base/build.ncl" in
let bash-bootstrap = import "../bash-bootstrap/build.ncl" in
let bun = import "../bun/build.ncl" in
let ca-certificates = import "../ca-certificates/build.ncl" in
let cmake = import "../cmake/build.ncl" in
let coreutils = import "../coreutils/build.ncl" in
let detbuild = import "../detbuild/build.ncl" in
let gcc = import "../gcc/build.ncl" in
let glibc = import "../glibc/build.ncl" in
let ninja = import "../ninja/build.ncl" in
let pcre2 = import "../pcre2/build.ncl" in
let pkgconf = import "../pkgconf/build.ncl" in
let rust = import "../rust/build.ncl" in
let toolchain = import "../toolchain/build.ncl" in

# omp is a single bun-compiled executable that embeds the TypeScript CLI and the
# Rust napi addon (pi_natives). The addon is built with the packaged stable rust
# under RUSTC_BOOTSTRAP, because upstream pins a nightly for two feature gates.
# bun here trusts the system store by default, so the executable reads
# /etc/ssl/certs; the Rust side makes no TLS client connections.
let version = "19.5.0" in
{
  name = "oh-my-pi",
  build_deps = [
    { file = "build.sh" } | Local,
    {
      url = "https://github.com/can1357/oh-my-pi/archive/refs/tags/v%{version}.tar.gz",
      sha256 = "5ea21075bdb8cb266c2e28d7e8b07fa3a35797f25e91a7205b61abecbe76ba86",
    } | Source,
    base,
    bun,
    cmake,
    # Deterministic getrandom/getentropy for the offline cargo build (see build.sh).
    detbuild,
    ninja,
    pkgconf,
    pcre2,
    rust,
    toolchain,
  ],

  runtime_deps = [
    ca-certificates,
    glibc,
    subsetOf gcc ["libgcc", "libstdcpp"],
    # The embedded addon loads libpcre2-8 at run time.
    subsetOf pcre2 ["libs"],
  ],

  # bun install and cargo fetch (see build.sh)
  needs =
    {
      dns = {},
      internet = {},
    } | Needs,

  cmd = "./build.sh",
  build_args = {
    include version,
  },

  outputs = {
    omp = { glob = "usr/bin/omp" } | OutputBin,
    docs = { glob = "usr/share/doc/oh-my-pi/*" } | OutputData,
  },

  attrs =
    {
      upstream_version = version,
      license_spdx = "MIT",
      build_cost_multiple = 3,
      source_provenance = {
        category = 'GithubRepo,
        owner = "can1357",
        repo = "oh-my-pi",
      },
      env_dir_mappings = [
        { read_only = false, path = "~/.omp", class = 'State },
      ],
    } | Attrs,

  tests = {
    smoketest = standaloneTest "/usr/bin/omp --version",
    # Loads the embedded addon and starts the bundled workers; they need a writable HOME.
    addon =
      {
        class = 'Standalone,
        test_deps = [bash-bootstrap, coreutils],
        cmds = [
          ["/bin/bash", "-c", "HOME=$(mktemp -d) && export HOME && /usr/bin/omp --smoke-test"],
        ],
      } | Test,
  },
} | BuildSpec
