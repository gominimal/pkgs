let { standaloneTest, subsetOf, Attrs, BuildSpec, Local, OutputBin, Test, .. } = import "minimal.ncl" in
let bash-bootstrap = import "../bash-bootstrap/build.ncl" in
let coreutils = import "../coreutils/build.ncl" in
let gcc-runtime = import "../gcc-runtime/build.ncl" in
let glibc = import "../glibc/build.ncl" in
let llvm = import "../llvm/build.ncl" in
let llvm-runtime = import "../llvm-runtime/build.ncl" in

# clangd, the C/C++ language server, without the rest of llvm: the binary is
# copied from the llvm build and loads its libraries from llvm-runtime.
# `subsetOf llvm ["clangd"]` would download the whole compiler suite.
{
  name = "clangd",
  build_deps = [
    { file = "build.sh" } | Local,
    bash-bootstrap,
    coreutils,
    llvm,
  ],
  runtime_deps = [
    glibc,
    subsetOf gcc-runtime ["libgcc", "libstdcpp"],
    # clang_headers: without them clangd reports <stddef.h> as missing.
    subsetOf llvm-runtime ["libllvm", "libclang_cpp", "clang_headers"],
  ],

  cmd = "./build.sh",
  outputs = {
    clangd = { glob = "usr/bin/clangd" } | OutputBin,
  },

  attrs =
    {
      upstream_version = llvm.attrs.upstream_version,
      license_spdx = llvm.attrs.license_spdx,
      repology_project = "llvm",
      source_provenance = llvm.attrs.source_provenance,
    } | Attrs,

  tests = {
    smoketest = standaloneTest "/usr/bin/clangd --version",
    # No llvm in the closure: clangd has to load its libraries and find clang's
    # builtin headers from llvm-runtime.
    checks_a_file =
      {
        class = 'Standalone,
        test_deps = [bash-bootstrap],
        cmds = [
          [
            "/bin/bash",
            "-c",
            "[ ! -e /usr/bin/clang ] || exit 2; printf '#include <stddef.h>\nsize_t n;\n' > h.c; out=$(/usr/bin/clangd --check=h.c 2>&1); rc=$?; printf '%s\n' \"$out\"; [ $rc -eq 0 ] && [[ $out != *'file not found'* ]]",
          ],
        ],
      } | Test,
  },
} | BuildSpec
