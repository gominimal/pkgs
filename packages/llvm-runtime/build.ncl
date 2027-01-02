let { subsetOf, Attrs, BuildSpec, Local, OutputData, OutputLib, Test, .. } = import "minimal.ncl" in
let bash-bootstrap = import "../bash-bootstrap/build.ncl" in
let coreutils = import "../coreutils/build.ncl" in
let gcc-runtime = import "../gcc-runtime/build.ncl" in
let glibc = import "../glibc/build.ncl" in
let libffi = import "../libffi/build.ncl" in
let llvm = import "../llvm/build.ncl" in
let zlib = import "../zlib/build.ncl" in
let zstd = import "../zstd/build.ncl" in

# llvm's shared libraries and clang's builtin headers as their own package.
# A program that only loads libLLVM, libclang or libclang-cpp depends on
# `subsetOf llvm-runtime [...]`, never `subsetOf llvm [...]`: an llvm subset
# still downloads the whole compiler suite (see AGENTS.md "Subsets").
# Its version and identity are llvm's (attrs below), so a scan of a closure that
# holds only llvm-runtime still matches advisories against LLVM. It rebuilds
# whenever llvm does.
{
  name = "llvm-runtime",
  build_deps = [
    { file = "build.sh" } | Local,
    bash-bootstrap,
    coreutils,
    llvm,
  ],
  runtime_deps = [
    glibc,
    libffi,
    zlib,
    zstd,
    subsetOf gcc-runtime ["libgcc", "libstdcpp"],
  ],

  cmd = "./build.sh",
  outputs = {
    libllvm = { glob = "usr/lib/libLLVM*.so*" } | OutputLib,
    # The C API library, which bindgen and other clang-sys users dlopen.
    libclang = { glob = "usr/lib/libclang.so*" } | OutputLib,
    # The C++ library that clang's own tools (clangd) link.
    libclang_cpp = { glob = "usr/lib/libclang-cpp.so*" } | OutputLib,
    # stddef.h, stdarg.h, the intrinsics...: anything that parses C through
    # libclang or libclang-cpp needs them, and finds them relative to itself.
    clang_headers = { glob = "usr/lib/clang/*/include/**" } | OutputData,
  },

  attrs =
    {
      upstream_version = llvm.attrs.upstream_version,
      license_spdx = llvm.attrs.license_spdx,
      repology_project = "llvm",
      source_provenance = llvm.attrs.source_provenance,
    } | Attrs,

  tests = {
    # No llvm in this test's closure, so every library must resolve its
    # DT_NEEDED against llvm-runtime and its runtime_deps alone. ld.so --list
    # prints "not found" for a missing dependency.
    loads_without_llvm =
      {
        class = 'Standalone,
        test_deps = [bash-bootstrap],
        cmds = [
          [
            "/bin/bash",
            "-c",
            "shopt -s nullglob; [ ! -e /usr/bin/clang ] || exit 2; ld=(/usr/lib/ld-linux*.so.*); [ ${#ld[@]} -eq 1 ] || exit 3; for l in /usr/lib/libLLVM.so /usr/lib/libclang.so /usr/lib/libclang-cpp.so; do [ -e \"$l\" ] || exit 4; out=$(\"${ld[0]}\" --list \"$l\") || exit 5; [[ $out == *'not found'* ]] && exit 6; done; exit 0",
          ],
        ],
      } | Test,
  },
} | BuildSpec
