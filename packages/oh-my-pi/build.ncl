let { standaloneTest, subsetOf, Attrs, BuildSpec, Local, Needs, OutputBin, OutputData, Source, Test, .. } = import "minimal.ncl" in
let base-build = import "../base-build/build.ncl" in
let bash-bootstrap = import "../bash-bootstrap/build.ncl" in
let bun = import "../bun/build.ncl" in
let ca-certificates = import "../ca-certificates/build.ncl" in
let cmake = import "../cmake/build.ncl" in
let coreutils = import "../coreutils/build.ncl" in
let detbuild = import "../detbuild/build.ncl" in
let gcc-runtime = import "../gcc-runtime/build.ncl" in
let glibc = import "../glibc/build.ncl" in
let ninja = import "../ninja/build.ncl" in
let patch = import "../patch/build.ncl" in
let pcre2 = import "../pcre2/build.ncl" in
let pkgconf = import "../pkgconf/build.ncl" in
let rust = import "../rust/build.ncl" in
let toolchain = import "../toolchain/build.ncl" in

# omp is a single bun-compiled executable that embeds the TypeScript CLI and the
# Rust napi addon (pi_natives). The addon is built with the packaged stable rust
# under RUSTC_BOOTSTRAP, because upstream pins a nightly for two feature gates.
# At run time omp can install onnxruntime-node, fastembed and @huggingface/transformers
# from npm on demand for its local-model features; those are prebuilt native code
# that this package does not build.
# bun here trusts the system store by default, so the executable reads
# /etc/ssl/certs; the Rust side makes no TLS client connections.
let version = "19.8.6" in
{
  name = "oh-my-pi",
  build_deps = [
    { file = "build.sh" } | Local,
    { file = "has-work-not-const.patch" } | Local,
    {
      url = "https://github.com/can1357/oh-my-pi/archive/refs/tags/v%{version}.tar.gz",
      sha256 = "1c98a5175ca5b5e83d0dfc83a31a8bf568803752ca120232a266b18bd36ca2e9",
    } | Source,
    base-build,
    bun,
    cmake,
    # Deterministic getrandom/getentropy for the offline cargo build (see build.sh).
    detbuild,
    ninja,
    patch,
    pkgconf,
    pcre2,
    rust,
    toolchain,
  ],

  runtime_deps = [
    ca-certificates,
    glibc,
    subsetOf gcc-runtime ["libgcc", "libstdcpp"],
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
    libexec = { glob = "usr/libexec/oh-my-pi/**", allow_executable = true } | OutputData,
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
    # manager.json two directories above the real binary makes omp skip its update check.
    managed =
      {
        class = 'Standalone,
        test_deps = [bash-bootstrap, coreutils],
        cmds = [
          ["/bin/bash", "-c", "set -e; test \"$(readlink -f /usr/bin/omp)\" = /usr/libexec/oh-my-pi/bin/omp; [[ \"$(< /usr/libexec/oh-my-pi/manager.json)\" == *'\"manager\":\"minimal\"'* ]]; /usr/bin/omp --version"],
        ],
      } | Test,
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
