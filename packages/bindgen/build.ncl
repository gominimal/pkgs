let { standaloneTest, subsetOf, Attrs, BuildSpec, Local, OutputBin, Source, Test, .. } = import "minimal.ncl" in
let base = import "../base/build.ncl" in
let bash-bootstrap = import "../bash-bootstrap/build.ncl" in
let rust = import "../rust/build.ncl" in
let toolchain = import "../toolchain/build.ncl" in

let glibc = import "../glibc/build.ncl" in
let gcc-runtime = import "../gcc-runtime/build.ncl" in
let llvm-runtime = import "../llvm-runtime/build.ncl" in

# bindgen — generates Rust FFI bindings from C/C++ headers by driving
# libclang. Packaged as a chromium-from-source build prerequisite
# (pkgmgr-rs#681): chromium's gn wires `rust_bindgen_root` and the
# official tarball's bundled bindgen is an x86-64-only prebuilt, so the
# arm64 build needs a system one. 0.72.1 is exactly Gentoo's floor for
# chromium 151.
#
# libclang is a RUNTIME dependency: bindgen dlopens libclang.so to parse
# headers, and needs clang's resource headers (usr/lib/clang/<ver>/) for
# builtin includes — both from llvm-runtime. bindgen finds those headers by
# running `clang`; where there is none, pass the directory yourself:
# `bindgen foo.h -- -resource-dir /usr/lib/clang/<ver>`.
let version = "0.73.2" in
{
  name = "bindgen",
  build_deps = [
    { file = "build.sh" } | Local,
    {
      url = "gs://minimal-staging-archives/rust-lang/rust-bindgen/v%{version}.tar.gz",
      sha256 = "5fc3277dd334e4bbbd7bdb8cad5d4fb87a667b2e95a2bae350a8d5424c280629",
      extract = true,
      strip_prefix = "rust-bindgen-%{version}",
    } | Source,
    base,
    rust,
    toolchain,
  ],
  runtime_deps = [
    glibc,
    subsetOf gcc-runtime ["libgcc"],
    subsetOf llvm-runtime ["libllvm", "libclang", "clang_headers"],
  ],

  cmd = "./build.sh",

  outputs = {
    bindgen = { glob = "usr/bin/bindgen" } | OutputBin,
  },

  attrs =
    {
      upstream_version = version,
      license_spdx = "BSD-3-Clause",
      source_provenance = {
        category = 'GithubRepo,
        owner = "rust-lang",
        repo = "rust-bindgen",
      },
    } | Attrs,

  tests = {
    smoketest = standaloneTest "/bin/bindgen --version",
    # --version never loads libclang; this does, and needs clang's stddef.h too.
    # -resource-dir because there is no `clang` here to ask (see above).
    generates_bindings =
      {
        class = 'Standalone,
        test_deps = [bash-bootstrap],
        cmds = [
          [
            "/bin/bash",
            "-c",
            "printf '#include <stddef.h>\nstruct probe { size_t n; };\n' > h.h; r=(/usr/lib/clang/*); [ ${#r[@]} -eq 1 ] || exit 2; out=$(/usr/bin/bindgen --formatter none h.h -- -resource-dir \"${r[0]}\") || exit 1; [[ $out == *'struct probe'* ]]",
          ],
        ],
      } | Test,
  },
} | BuildSpec
