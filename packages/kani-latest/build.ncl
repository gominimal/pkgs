let { subsetOf, Attrs, BuildSpec, Local, OutputBin, OutputData, Source, Test, .. } =
  import "minimal.ncl"
in
let { target, .. } = import "config.ncl" in
let base = import "../base/build.ncl" in
let base-build = import "../base-build/build.ncl" in
let bash-bootstrap = import "../bash-bootstrap/build.ncl" in
let grep = import "../grep/build.ncl" in
let toolchain = import "../toolchain/build.ncl" in
let glibc = import "../glibc/build.ncl" in
let zlib = import "../zlib/build.ncl" in
let gcc = import "../gcc/build.ncl" in
let binutils = import "../binutils/build.ncl" in
let cbmc = import "../cbmc/build.ncl" in
let kissat = import "../kissat/build.ncl" in

# Kani at an unreleased main commit, for work that needs changes past the last
# release (`kani` stays on releases). Versioned by the commit's date.
let version = "20261130" in
let commit = "02261a064d757bbaa5dd10e51f35d26d957131c3" in
# The workspace version at that commit (Cargo.toml), which names the bundle
# directory kani-driver looks for under KANI_HOME. build.sh checks it.
let kani_version = "0.68.0" in
# The commit's rust-toolchain.toml. Kani links rustc_private, so the nightly
# must match exactly; build.sh checks it.
let nightly = "2026-11-23" in

# The official nightly component tarballs, mirrored to gs:// as for
# rust-nightly-charon (same files as static.rust-lang.org/dist/<date>/, verified
# against its .sha256 files before upload).
let component = fun base_name amd64_sha arm64_sha =>
  (match {
    { arch = 'Amd64, .. } =>
      {
        url = "gs://minimal-staging-archives/%{base_name}-%{nightly}-x86_64-unknown-linux-gnu.tar.xz",
        sha256 = amd64_sha,
        extract = false,
      } | Source,
    { arch = 'Arm64, .. } =>
      {
        url = "gs://minimal-staging-archives/%{base_name}-%{nightly}-aarch64-unknown-linux-gnu.tar.xz",
        sha256 = arm64_sha,
        extract = false,
      } | Source,
  }
  ) target
in
{
  name = "kani-latest",
  # Kani, AWS's bounded model checker for Rust: `cargo kani` compiles a crate
  # with kani-compiler (a rustc driver) to CBMC's goto format and checks its
  # #[kani::proof] harnesses with CBMC + kissat. Same layout as the `kani`
  # package, under /usr/lib/kani-latest; both install /usr/bin/kani and
  # /usr/bin/cargo-kani, so use one or the other in a session.
  build_deps = [
    { file = "build.sh" } | Local,
    {
      # `gh api repos/model-checking/kani/tarball/<commit>`, mirrored.
      url = "gs://minimal-staging-archives/model-checking/kani/%{commit}.tar.gz",
      sha256 = "3f7867e1c7cf0a2c9da4a49fe3f62a4d75eb2b0074953b42fcbfa836eb42ebfc",
      extract = true,
      strip_prefix = "model-checking-kani-02261a0",
    } | Source,
    # `cargo vendor --locked --versioned-dirs -s <rust-src>/library/Cargo.toml`
    # of the kani workspace at this commit, with the nightly's own cargo, so
    # `-Z build-std` resolves offline too (306 crates), plus the `charon`
    # submodule at kani's pin (e21fb23e), which the GitHub archive omits and
    # cargo needs to resolve the workspace (kani-compiler's optional `llbc`
    # feature). Packed deterministically: sorted, mtime 0, root:root, gzip -n.
    {
      url = "gs://minimal-staging-archives/kani-latest/kani-deps-02261a0.tar.gz",
      sha256 = "c0941ac96fa82331f428bde9e4a3b8fbb8d7d45f0c4cf56efb7d8f19b5640772",
      extract = false,
    } | Source,
    component
      "rustc-nightly"
      "22d93b5ea690a6eedb9972108a32030876f3f372155c08652298d714e9e1b17c"
      "82103bf892da5c9cfabd5ca56da63bd89dd4285e972ace491aaf5315790b1cc6",
    component
      "cargo-nightly"
      "e515089c554f87e6a1fb21072649c262388c996e11ffbc54be937a516c53c63c"
      "a69d0e02848659ff50f96f1adca6a6ebd943ea9d0b5c90a89ba5c0422d601a3c",
    component
      "rust-std-nightly"
      "c7ba9cc42f520251c73791f886495d6bf23e91288fec6e155056f70716b7b97b"
      "31eb781a31448750c6e6d99a8e9da8bbc744852350a6deced8cecfcc313e6ec7",
    component
      "rustc-dev-nightly"
      "3844a001a4c645dd6009c0306885887e507f177d8774ab8e41ec946d561711a3"
      "d37dd42478dfd2344486eaf4e520acae38da0b486c1ef1dd2bcf64660d4fed43",
    # rustfmt: `--concrete-playback=inplace` formats the test it writes back.
    component
      "rustfmt-nightly"
      "8f00725d33ed543657fca546bd29da6752c01ddac7ca06a396fad2b4f119a9b8"
      "e7075a5406cf2474441dc1066ed16b446a6d66c6cf4e634b4f06f8cc7affa179",
    {
      url = "gs://minimal-staging-archives/rust-src-nightly-%{nightly}.tar.xz",
      sha256 = "5d631fdd8b62d5be94c9d7a9eebba032e0be1c06c3d86ea8a1b7b8144a6bffdc",
      extract = false,
    } | Source,
    base-build,
    toolchain,
    # The bundler copies these from PATH; build.sh swaps the copies for links.
    cbmc,
    kissat,
  ],

  runtime_deps = [
    base, # /bin/sh for the kani / cargo-kani wrappers
    glibc,
    zlib,
    subsetOf gcc ["libgcc", "libstdcpp"],
    # Kani runs CBMC and kissat by name (bundle bin/ links to them).
    cbmc,
    kissat,
    # `cargo kani` links build scripts and proc-macros of the crate under test;
    # the wrappers point cargo's linker at gcc.
    gcc,
    binutils,
  ],

  cmd = "./build.sh",
  build_args = {
    include kani_version,
    include nightly,
  },

  outputs = {
    kani = { glob = "usr/bin/kani" } | OutputBin,
    cargo-kani = { glob = "usr/bin/cargo-kani" } | OutputBin,
    tree = { glob = "usr/lib/kani-latest/**", allow_executable = true } | OutputData,
  },

  attrs =
    {
      upstream_version = version,
      # The bundled toolchain ships libLLVM; the rustc tarball's COPYRIGHT.html
      # gives src/llvm-project as "Apache-2.0 WITH LLVM-exception AND NCSA".
      license_spdx = "(Apache-2.0 OR MIT) AND Apache-2.0 WITH LLVM-exception AND NCSA",
      source_provenance = {
        category = 'GithubRepo,
        owner = "model-checking",
        repo = "kani",
      },
    } | Attrs,

  tests = {
    smoke =
      {
        class = 'Standalone,
        test_deps = [bash-bootstrap, grep],
        cmds = [
          ["/bin/bash", "-c", "kani --version | grep -q '%{kani_version}' && test -d /usr/lib/kani-latest/kani-%{kani_version}"],
          # A harness Kani must refute: u8 addition overflows.
          ["/bin/bash", "-c", "printf '#[kani::proof]\\nfn h(){ let a: u8 = kani::any(); let b: u8 = kani::any(); let _ = a + b; }\\n' > /tmp/bad.rs; kani /tmp/bad.rs >/tmp/bad.out 2>&1; test $? -ne 0 && grep -q 'VERIFICATION:- FAILED' /tmp/bad.out"],
          # And one it must prove.
          ["/bin/bash", "-c", "printf '#[kani::proof]\\nfn h(){ let a: u8 = kani::any(); let b: u8 = kani::any(); let _ = a.wrapping_add(b); }\\n' > /tmp/ok.rs; kani /tmp/ok.rs >/tmp/ok.out 2>&1 && grep -q 'VERIFICATION:- SUCCESSFUL' /tmp/ok.out"],
        ],
      } | Test,
  },
} | BuildSpec
