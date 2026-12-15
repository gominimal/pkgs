let { subsetOf, Attrs, BuildSpec, Local, OutputBin, OutputData, Source, Test, .. } =
  import "minimal.ncl"
in
let { target, .. } = import "config.ncl" in
let base = import "../base/build.ncl" in
let base-build = import "../base-build/build.ncl" in
let bash-bootstrap = import "../bash-bootstrap/build.ncl" in
let grep = import "../grep/build.ncl" in
let toolchain = import "../toolchain/build.ncl" in
let git = import "../git/build.ncl" in
let glibc = import "../glibc/build.ncl" in
let zlib = import "../zlib/build.ncl" in
let gcc = import "../gcc/build.ncl" in
let binutils = import "../binutils/build.ncl" in
let z3-4-16-0 = import "../z3-4.16.0/build.ncl" in

let version = "0.2026.11.29.f823b28" in
let sha = "f823b28ad5034dfc7cd88674241558cf543682e0" in
# Verus's rust-toolchain.toml channel, with rustc-dev (rust_verify links
# rustc_private). The `rust` package ships no rustc-dev, so the toolchain is
# vendored privately even when the versions agree.
let rust = "1.100.0" in
let z3 = "4.16.0" in

# The official stable component tarballs, mirrored to gs:// (verified against
# static.rust-lang.org's .sha256 files before upload).
let component = fun base_name amd64_sha arm64_sha =>
  (match {
    { arch = 'Amd64, .. } =>
      {
        url = "gs://minimal-staging-archives/%{base_name}-%{rust}-x86_64-unknown-linux-gnu.tar.xz",
        sha256 = amd64_sha,
        extract = false,
      } | Source,
    { arch = 'Arm64, .. } =>
      {
        url = "gs://minimal-staging-archives/%{base_name}-%{rust}-aarch64-unknown-linux-gnu.tar.xz",
        sha256 = arm64_sha,
        extract = false,
      } | Source,
  }
  ) target
in
{
  name = "verus-latest",
  # Tracks upstream's newest weekly stable release (tags release/0.YYYY.MM.DD.<sha>).
  # Each release re-pins its Rust toolchain and z3, so a bump re-mirrors the
  # toolchain components, re-vendors the crates and may add a z3-x.y.z package
  # (pkgmgr's toolchain-bundle bump does this; see gominimal/pkgmgr-rs).
  # Verus: SMT-based verification of Rust code annotated with specs and proofs.
  # rust_verify checks the crate, vstd is the verified standard library, z3
  # 4.16.0 is the solver (Verus refuses any other version).
  # Single-file `verus` uses the vstd built here and needs no network.
  # `cargo verus` projects depend on vstd from crates.io (upstream's design: the
  # release's toolchain manifest names a registry vstd), so the first
  # `cargo verus verify` fetches vstd, its five verus_* siblings and their deps.
  build_deps = [
    { file = "build.sh" } | Local,
    {
      url = "https://github.com/verus-lang/verus/archive/refs/tags/release/%{version}.tar.gz",
      sha256 = "b933cb1b81d1f8fc1384ce020f604d7944df3b23615aff78b271d905eb8ec635",
      extract = true,
      strip_prefix = "verus-release-%{version}",
    } | Source,
    # `cargo vendor --locked --versioned-dirs` of source/ (372 crates incl. the
    # utaal/getopts git fork). Packed deterministically: sorted, mtime 0,
    # root:root, gzip -n.
    {
      url = "gs://minimal-staging-archives/verus-vendor-%{version}.tar.gz",
      sha256 = "27db0876576befbf54faab352a57618754f89580a098ac991393c485d2ccb206",
      extract = false,
    } | Source,
    component
      "rustc"
      "f1d0b1dec81dab6f523cd098507763487b0d4bd7fd2c87582f154128719be03b"
      "fcbfa5b8a0cb28f0c4edfb6dda6910ee910993db31f05258613f5cd5b851263a",
    component
      "cargo"
      "7e29ce07d7c6e92d1826870575ba27d57fff6cb3e754aa57d99099cb88fab35d"
      "d07ee80eb6ba3c5845c554ac88086e1ff5d63f83d99c3c09cb32504cbedd6844",
    component
      "rust-std"
      "4591b6486594ded52ecd6135db95bf9355bbd3ca7a380888b141528bbcf9a5d4"
      "c73f62fbe5d837f9807ed9e0076575dd8d3475c79af2b30e3570d328e6713f8f",
    component
      "rustc-dev"
      "d392d050c615f9aa85b46e6267c1d2a72ca41d8b2216a13895c872a2ee18cac6"
      "43e8dac7efe0c7063323510ab902fd5df8bcefe8198d2b7971d6ded58c4e26f3",
    base-build,
    toolchain,
    # Verus's build scripts read version info from git (see build.sh).
    git,
    # vstd is verified during the build.
    z3-4-16-0,
  ],

  runtime_deps = [
    base, # /bin/sh for the verus / cargo-verus wrappers
    glibc,
    zlib,
    subsetOf gcc ["libgcc", "libstdcpp"],
    z3-4-16-0,
    # `verus --compile` and `cargo verus` link through the toolchain; the
    # wrappers point the linker at gcc.
    gcc,
    binutils,
    # `cargo verus new` runs `git init` and aborts if it fails.
    git,
  ],

  cmd = "./build.sh",
  build_args = {
    include version,
    include sha,
    include rust,
    include z3,
  },

  outputs = {
    verus = { glob = "usr/bin/verus" } | OutputBin,
    cargo-verus = { glob = "usr/bin/cargo-verus" } | OutputBin,
    tree = { glob = "usr/lib/verus/**", allow_executable = true } | OutputData,
  },

  attrs =
    {
      upstream_version = version,
      # Verus is MIT. The bundled toolchain is MIT OR Apache-2.0 and ships libLLVM; the
      # rustc tarball's COPYRIGHT.html gives src/llvm-project as
      # "Apache-2.0 WITH LLVM-exception AND NCSA".
      license_spdx = "MIT AND (MIT OR Apache-2.0) AND Apache-2.0 WITH LLVM-exception AND NCSA",
      source_provenance = {
        category = 'GithubRepo,
        owner = "verus-lang",
        repo = "verus",
      },
    } | Attrs,

  tests = {
    smoke =
      {
        class = 'Standalone,
        test_deps = [bash-bootstrap, grep],
        cmds = [
          # A postcondition Verus must reject...
          ["/bin/bash", "-c", "printf 'use vstd::prelude::*;\\nverus!{\\nfn inc(x: u8) -> (r: u8) requires x < 255 ensures r == x { x + 1 }\\nfn main(){}\\n}\\n' > /tmp/bad.rs; verus /tmp/bad.rs >/tmp/bad.out 2>&1; test $? -ne 0 && grep -q 'postcondition not satisfied' /tmp/bad.out"],
          # ...and the corrected one it must prove.
          ["/bin/bash", "-c", "printf 'use vstd::prelude::*;\\nverus!{\\nfn inc(x: u8) -> (r: u8) requires x < 255 ensures r == x + 1 { x + 1 }\\nfn main(){}\\n}\\n' > /tmp/ok.rs; verus /tmp/ok.rs >/tmp/ok.out 2>&1 && grep -qE '[1-9][0-9]* verified, 0 errors' /tmp/ok.out"],
          # cargo-verus knows its own release (build.sh step 3): `new` resolves
          # the vstd dependency from the compiled-in toolchain manifest.
          ["/bin/bash", "-c", "cd /tmp && cargo-verus verus new --bin p >/tmp/new.out 2>&1 && grep -qE '^vstd = \"=0\\.0\\.0-[0-9]{4}-[0-9]{2}-[0-9]{2}-[0-9]{4}\"$' p/Cargo.toml && test -f p/src/main.rs"],
        ],
      } | Test,
  },
} | BuildSpec
