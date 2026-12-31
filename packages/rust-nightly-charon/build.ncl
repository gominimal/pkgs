# The pinned nightly Rust toolchain WITH `rustc-dev` that AeneasVerif/charon
# needs (`rust-toolchain.toml` → a dated nightly + rustc-dev/rust-src). charon
# is a `rustc_private` tool: it links the compiler's internal crates
# (librustc_driver, …), so a normal stable `rust` won't do.
#
# This is a PREBUILT (binary) toolchain — we mirror the official
# `static.rust-lang.org/dist/<date>/` component tarballs to gs:// and
# assemble a sysroot via each component's `install.sh`. A rustc-dev toolchain is
# a bootstrap tool (rustc's own build ships a binary stage0), so a from-source
# build buys nothing here; every tarball is pinned by sha256.
let { subsetOf, Attrs, BuildSpec, Local, OutputBin, OutputData, OutputLib, Source, Test, .. } =
  import "minimal.ncl"
in
let { target, .. } = import "config.ncl" in
let base-build = import "../base-build/build.ncl" in
let bash-bootstrap = import "../bash-bootstrap/build.ncl" in
let glibc = import "../glibc/build.ncl" in
let zlib = import "../zlib/build.ncl" in
let gcc = import "../gcc/build.ncl" in
let gcc-runtime = import "../gcc-runtime/build.ncl" in
let toolchain = import "../toolchain/build.ncl" in

let date = "2026-11-25" in
# An arch-selected component tarball (raw — build.sh runs its install.sh).
let component = fun base_name amd64_sha arm64_sha =>
  (match {
    { arch = 'Amd64, .. } =>
      {
        url = "gs://minimal-staging-archives/%{base_name}-%{date}-x86_64-unknown-linux-gnu.tar.xz",
        sha256 = amd64_sha,
        extract = false,
      } | Source,
    { arch = 'Arm64, .. } =>
      {
        url = "gs://minimal-staging-archives/%{base_name}-%{date}-aarch64-unknown-linux-gnu.tar.xz",
        sha256 = arm64_sha,
        extract = false,
      } | Source,
  }
  ) target
in
{
  name = "rust-nightly-charon",
  build_deps = [
    { file = "build.sh" } | Local,
    # rustc + cargo + rust-std + rustc-dev, per-arch. rust-src is arch-independent.
    component
      "rustc-nightly"
      "71ed6c30175f78e78e1a4003b5db7a32e63b9058a68edb0df11daec45b032351"
      "f891bb303fd4b7a9236456b3f4c4e7aa7c261bb4477119e1d37511f9d5210b45",
    component
      "cargo-nightly"
      "6118016c9949e3847e2e777f027fce98f6fa18112cc9422cc81934dd0ddbac92"
      "f3b2478246e3f1766bb7cddc9ddd3d7d01b4fd3f301561d9b874d97df3c97434",
    component
      "rust-std-nightly"
      "63ee6f6e50903e58f777689515cca1103293b946f43daedd6a8ed548c16e1adf"
      "327edc328eecf951ebea42e62c5fd6fd3adc04262695672c4b7ae3bfb0e9cddd",
    component
      "rustc-dev-nightly"
      "227775664fb1e53d2fabdd2ab39940074fe887a393761e043afb95c0cf95f38a"
      "f527f2e0c71fb975e0845de7d3cdbaa4c41c62ec97d5586d396ff2d28127a842",
    {
      url = "gs://minimal-staging-archives/rust-src-nightly-%{date}.tar.xz",
      sha256 = "b09ed413d50914407010a148c48ed9e52964a00ddfbd500ccc216f620fed028b",
      extract = false,
    } | Source,
    base-build,
    toolchain,
  ],
  runtime_deps = [
    glibc,
    zlib,
    subsetOf gcc-runtime ["libgcc", "libstdcpp"],
  ],
  cmd = "./build.sh",
  outputs = {
    rustc = { glob = "usr/bin/rustc" } | OutputBin,
    cargo = { glob = "usr/bin/cargo" } | OutputBin,
    rustdoc = { glob = "usr/bin/rustdoc" } | OutputBin,
    # librustc_driver + the bundled libLLVM.so* rustc dynamically links (rustc's
    # RUNPATH is $ORIGIN/../lib). A narrow librustc_driver-only glob silently
    # dropped libLLVM → rustc exited 127 at runtime. Captured as OutputData (not
    # OutputLib) because libLLVM-22-*.so is a symlink to libLLVM.so.22.1-*, which
    # OutputLib's ELF validator rejects ("unknown file magic").
    libs = { glob = "usr/lib/*.so*", allow_executable = true } | OutputData,
    rustlib = { glob = "usr/lib/rustlib/**", allow_executable = true } | OutputData,
  },
  attrs =
    {
      upstream_version = "nightly-%{date}",
      # usr/lib ships libLLVM; the rustc tarball's COPYRIGHT.html
      # gives src/llvm-project as "Apache-2.0 WITH LLVM-exception AND NCSA".
      license_spdx = "(MIT OR Apache-2.0) AND Apache-2.0 WITH LLVM-exception AND NCSA",
      source_provenance = {
        category = 'GithubRepo,
        owner = "rust-lang",
        repo = "rust",
      },
    } | Attrs,
  tests = {
    # The reason this package exists: prove the assembled toolchain can compile a
    # `rustc_private` crate — i.e. that rustc-dev's internal crates (rustc_driver,
    # rustc_interface, …) resolve against the sysroot. `--emit=metadata` type-checks
    # + resolves the extern crates without codegen/link, so no C linker is needed.
    rustc_private_resolves =
      {
        class = 'Standalone,
        test_deps = [bash-bootstrap, glibc, zlib, gcc],
        cmds = [
          ["/usr/bin/rustc", "--version"],
          [
            "/bin/sh",
            "-c",
            "printf '#![feature(rustc_private)]\\nextern crate rustc_driver;\\nextern crate rustc_interface;\\nextern crate rustc_span;\\npub fn main() {}\\n' > /tmp/probe.rs && /usr/bin/rustc --edition 2021 --crate-type=lib --emit=metadata /tmp/probe.rs -o /tmp/probe.rmeta && echo RUSTC_PRIVATE_RESOLVES_OK",
          ],
        ],
      } | Test,
  },
} | BuildSpec
