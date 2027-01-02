# pkgmgr: bootstrap_rung = "rust"
let { subsetOf, Attrs, BuildSpec, OutputData, Source, Test, .. } = import "minimal.ncl" in
let { target, .. } = import "config.ncl" in
let base = import "../base/build.ncl" in
let gcc-runtime = import "../gcc-runtime/build.ncl" in
let libffi = import "../libffi/build.ncl" in
let libssh2 = import "../libssh2/build.ncl" in
# LLVM 23: the default `llvm` (23.1.x), whose /usr/lib/libLLVM.so.23.1 librustc_driver loads.
# When the default moves to 24 this rung needs LLVM 23 from somewhere else (a prefixed llvm-23
# line, ../llvm/versioned.ncl) or a newer stage0; its rustc_version test fails until then.
let llvm-runtime = import "../llvm-runtime/build.ncl" in
let openssl-3-5 = import "../openssl-3.5/build.ncl" in
let sqlite = import "../sqlite/build.ncl" in
let zlib = import "../zlib/build.ncl" in
# rustc-1.100.0: the stage0 for `rust`, from gen-18 of gominimal/bootstrap: the top of the Rust ladder,
# mrustc 0.12.0 (C++, built by the hex0-rooted gcc) -> mrustc-rustc-1.90.0 -> rustc-1.91.1 -> 1.92.0
# -> 1.93.1 -> 1.94.1 -> 1.95.0 -> 1.96.0 -> 1.97.1 -> 1.98.1 -> 1.99.1 -> 1.100.0, every rung built on
# the hex0-rooted toolchain. Built against LLVM 23 (bootstrap's llvm-23). Installs the whole
# toolchain at /usr/lib/rustc-1.100.0 (bin/ + lib/); nothing lands on /usr/bin.
#
# Objects from gen-18's manifest (gominimal/bootstrap#21): built and compared on two machines per
# arch, byte-identical. Names are <pkg>-<version>-<arch>.tar.zst.
let version = "1.100.0" in
let amd64_sha256 = "762310683c59bf3cfc949131382057c74fdb1e96aeec8cc2ca0ea70ddb12e150" in
let arm64_sha256 = "ff1f441379c3d26a1563a8a85f2c049295527623d6b0396bb743489b310f9e77" in
{
  name = "rustc-1.100.0",
  prebuilt = true,
  build_deps = [
    match {
      { arch = 'Amd64, .. } =>
        {
          url = "gs://minimal-bootstrap/gen-18/sha256/%{amd64_sha256}/rustc-1.100.0-1.100.0-x86_64.tar.zst",
          sha256 = amd64_sha256,
          extract = true,
        } | Source,
      { arch = 'Arm64, .. } =>
        {
          url = "gs://minimal-bootstrap/gen-18/sha256/%{arm64_sha256}/rustc-1.100.0-1.100.0-aarch64.tar.zst",
          sha256 = arm64_sha256,
          extract = true,
        } | Source,
    } target,
  ],
  # librustc_driver loads libLLVM.so.23.1 at run time (built `host-llvm: external, link-shared`,
  # no RUNPATH), from the default `llvm`'s /usr/lib on the standard search path; cargo links libssh2, libssl.so.3 (openssl-3.5, the
  # ladder's openssl line), libz and libsqlite3; the binaries run on the standard loader.
  # The list covers the DT_NEEDED of every ELF in both objects.
  runtime_deps = [
    libffi,
    libssh2,
    subsetOf llvm-runtime ["libllvm"],
    openssl-3-5,
    sqlite,
    zlib,
    subsetOf gcc-runtime ["libgcc", "libstdcpp"],
  ],
  # the binary runs from its own runtime closure, outside any build sandbox; libLLVM.so.23.1 is
  # the default llvm's, in /usr/lib
  tests = {
    rustc_version =
      {
        class = 'Standalone,
        test_deps = [base],
        cmds = [["/usr/lib/rustc-1.100.0/bin/rustc", "-vV"]],
      } | Test,
  },
  outputs = {
    toolchain = { glob = "usr/lib/rustc-1.100.0/**", allow_executable = true } | OutputData,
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
    } | Attrs,
} | BuildSpec
