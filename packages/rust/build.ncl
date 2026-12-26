let { standaloneTest, subsetOf, Attrs, BuildSpec, Local, Needs, OutputBin, OutputData, OutputLib, Source, Test, .. } = import "minimal.ncl" in
let { target, .. } = import "config.ncl" in
let base = import "../base/build.ncl" in
let bash-bootstrap = import "../bash-bootstrap/build.ncl" in
let cmake = import "../cmake/build.ncl" in
let curl = import "../curl/build.ncl" in
let llvm = import "../llvm/build.ncl" in
let llvm-runtime = import "../llvm-runtime/build.ncl" in
let openssl = import "../openssl/build.ncl" in
let pkgconf = import "../pkgconf/build.ncl" in
let python-bootstrap = import "../python-bootstrap/build.ncl" in
let sqlite = import "../sqlite/build.ncl" in
let libffi = import "../libffi/build.ncl" in
let libssh2 = import "../libssh2/build.ncl" in
let toolchain = import "../toolchain/build.ncl" in
let gcc-runtime = import "../gcc-runtime/build.ncl" in
let rustc-1-100-0 = import "../rustc-1.100.0/build.ncl" in # the stage0
let version = "1.101.0" in
{
  name = "rust",
  build_deps =
    [
      { file = "bootstrap.toml" } | Local,
      { file = "build.sh" } | Local,
      {
        url = "gs://minimal-staging-archives/rustc-%{version}-src.tar.xz",
        sha256 = "cbf1722005834f9a35d2154c8030a20a948da03c5299d6aa33dbca82ea43a04a",
        extract = true,
        strip_prefix = "rustc-%{version}-src",
      } | Source,
      base,
      cmake,
      curl,
      # the stage0 cargo is dynamically linked against libssh2.so.1
      libssh2,
      # clang and llvm-config: x.py builds and links with them (bootstrap.toml)
      llvm,
      pkgconf,
      python-bootstrap,
      toolchain,
    ]
    # stage0 = rustc-1.100.0 on BOTH arches (1.101.0's src/stage0 pins 1.100.0; x.py's
    # check_stage0_version accepts any 1.100.x): the top of the source-only ladder mrustc 0.12.0 ->
    # rustc-1.90.0 -> ... -> 1.99.1 -> 1.100.0, built in gominimal/bootstrap (gen-18, on LLVM 23).
    # build.sh injects it into bootstrap.toml [build] rustc/cargo; x.py never downloads a stage0.
    @ [rustc-1-100-0],
  # The build itself is offline (build.sh stubs curl/wget/git and fails on any attempt). The flags stay
  # because the builder grants a package network access when ANY of its dependencies declares it, and
  # the Rust programs that depend on this package still fetch their crates during their own builds.
  needs =
    {
      dns = {},
      internet = {},
    } | Needs,
  runtime_deps = [
    # libssh2 must also be a runtime dep: the shipped cargo carries a DT_NEEDED on libssh2.so.1.
    libssh2,
    libffi,
    # librustc_driver links libLLVM. The rest of llvm is a build dep only.
    subsetOf llvm-runtime ["libllvm"],
    openssl,
    sqlite,
    subsetOf gcc-runtime ["libgcc", "libstdcpp"],
  ],

  cmd = "./build.sh",
  outputs = {
    # rust-gdb/rust-lldb require a shell, but in practice they are always gonna be used in an environment with a shell
    # so its better just to disable the lint
    bins = { glob = "usr/bin/*", allow_missing_interpreter = true } | OutputBin,

    librustc_driver = { glob = "usr/lib/librustc_driver*.so" } | OutputLib,
    rustlib = { glob = "usr/lib/rustlib/**", allow_executable = true } | OutputData,
    rust-analyzer-proc-macro-srv = { glob = "usr/libexec/rust-analyzer-proc-macro-srv" } | OutputBin,

    mans = { glob = "usr/share/man/**" } | OutputData,
  },

  attrs =
    {
      upstream_version = version,
      license_spdx = "MIT OR Apache-2.0",
      source_provenance = {
        category = 'GithubRepo,
        owner = "rust-lang",
        repo = "rust",
      },
      env_state_wiring = {
        env_var = "CARGO_HOME",
        prefix = "cargo",
      },
      build_cost_multiple = 3,
    } | Attrs,

  tests = {
    smoketest = standaloneTest "/usr/bin/rustc --version",
    # No `-C linker` anywhere: the compiled-in default linker (bootstrap.toml `default-linker`)
    # must exist.  toolchain supplies gcc, binutils and glibc's crt/libc; it stays a test dep
    # rather than a runtime dep so rust's closure does not grow.
    default_linker_rustc =
      {
        class = 'Standalone,
        test_deps = [bash-bootstrap, toolchain],
        cmds = [
          ["/usr/bin/bash", "-c", "printf 'fn main() { println!(\"hello rust\"); }\\n' > hello.rs && /usr/bin/rustc hello.rs -o h && out=\"$(./h)\" && [ \"$out\" = 'hello rust' ]"],
        ],
      } | Test,
    default_linker_cargo =
      {
        class = 'Standalone,
        test_deps = [bash-bootstrap, toolchain],
        cmds = [
          ["/usr/bin/bash", "-c", "export CARGO_HOME=\"$PWD/cargo-home\" RUSTC=/usr/bin/rustc && /usr/bin/cargo new --offline --vcs none hi && cd hi && /usr/bin/cargo build --offline && out=\"$(./target/debug/hi)\" && [ \"$out\" = 'Hello, world!' ]"],
        ],
      } | Test,
    # cargo test on a library crate runs doctests through rustdoc; bootstrap.toml ships rustdoc only
    # because its build.tools list names it, so this fails if a tools edit drops it again.
    cargo_doctest =
      {
        class = 'Standalone,
        test_deps = [bash-bootstrap, toolchain],
        cmds = [
          ["/usr/bin/bash", "-c", "export CARGO_HOME=\"$PWD/cargo-home\" RUSTC=/usr/bin/rustc && /usr/bin/cargo new --offline --vcs none --lib dt && cd dt && printf '/// %s\\n/// assert_eq!(dt::two(), 2);\\n/// %s\\npub fn two() -> u32 { 2 }\\n' '```' '```' > src/lib.rs && out=\"$(/usr/bin/cargo test --offline 2>&1)\"; rc=$?; printf '%s\\n' \"$out\"; [ \"$rc\" = 0 ] && [[ \"$out\" == *'Doc-tests dt'*'src/lib.rs - two (line '*') ... ok'* ]]"],
        ],
      } | Test,
  },
} | BuildSpec
