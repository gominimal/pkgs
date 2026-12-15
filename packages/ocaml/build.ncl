let { Attrs, BuildSpec, Local, OutputBin, OutputData, OutputLib, Source, Test, .. } = import "minimal.ncl" in
let base-build = import "../base-build/build.ncl" in
let bash-bootstrap = import "../bash-bootstrap/build.ncl" in
let toolchain = import "../toolchain/build.ncl" in
let make = import "../make/build.ncl" in
let glibc = import "../glibc/build.ncl" in
let coreutils = import "../coreutils/build.ncl" in
let grep = import "../grep/build.ncl" in
let ocaml-5-5-2 = import "../ocaml-5.5.2/build.ncl" in # the boot compiler, from gominimal/bootstrap gen-13
let version = "5.5.2" in
{
  name = "ocaml",
  build_deps = [
    { file = "build.sh" } | Local,
    {
      # https://github.com/ocaml/ocaml/releases/download/5.5.2/ocaml-5.5.2.tar.gz
      url = "gs://minimal-staging-archives/ocaml-%{version}.tar.gz",
      sha256 = "bb3ffef5e4fce4f04915b9f254f570663311e1f227fd669aa87a5ef7de9a1523",
      extract = true,
      strip_prefix = "ocaml-%{version}",
    } | Source,
    base-build,
    toolchain,
    make,
    ocaml-5-5-2,
  ],
  # The tarball's own boot/ocamlc bytecode is deleted; build.sh boots from ocaml-5.5.2's
  # bytecode compiler instead (gen-13 of gominimal/bootstrap, a source-only ladder from camlboot).
  # NO `needs { internet }`: the entire build is offline.
  #
  # runtime_deps: `ocamlopt` links every native binary by invoking the gcc
  # DRIVER (gcc -> cc1 -> collect2 -> ld), not ld directly — that driver lives
  # in gcc's `bins` + `libexec_bins`, NOT the `libgcc` subset (which is only
  # libgcc_s.so). So carry the full `toolchain` (binutils + gcc + glibc), not
  # `subsetOf gcc ["libgcc"]`.
  runtime_deps = [
    glibc,
    toolchain,
  ],

  cmd = "./build.sh",

  outputs = {
    bins = { glob = "usr/bin/*" } | OutputBin,
    # The stdlib tree: *.cma/.cmxa/.cmi/.cmx/.a plus stublibs *.so and the
    # `expunge`/`extract_crc` helper executables — hence allow_executable.
    stublibs = { glob = "usr/lib/ocaml/stublibs/*.so*" } | OutputLib,
    stdlib = { glob = "usr/lib/ocaml/**", allow_executable = true } | OutputData,
  },

  attrs =
    {
      upstream_version = version,
      # VERIFY -only vs -or-later against the tarball LICENSE (importer F1 guard).
      license_spdx = "LGPL-2.1-only WITH OCaml-LGPL-linking-exception",
      source_provenance = {
        category = 'GithubRepo,
        owner = "ocaml",
        repo = "ocaml",
      },
      build_cost_multiple = 3,
    } | Attrs,

  tests = {
    version_check =
      {
        class = 'Standalone,
        test_deps = [bash-bootstrap, grep, coreutils],
        cmds = [
          ["/bin/bash", "-c", "/usr/bin/ocaml -version | grep -q '%{version}'"],
        ],
      } | Test,
    # The real proof the toolchain is whole: bytecode AND native compilation of
    # a trivial program, exercising ocamlc, ocamlopt, and the gcc driver
    # ocamlopt shells out to.
    compile_bytecode_and_native =
      {
        class = 'Standalone,
        test_deps = [bash-bootstrap, toolchain, grep, coreutils],
        cmds = [
          ["/bin/bash", "-c", "echo 'let () = print_string \"ok\"' > t.ml && /usr/bin/ocamlc t.ml -o tb && ./tb | grep -q ok"],
          ["/bin/bash", "-c", "echo 'let () = print_string \"ok\"' > t.ml && /usr/bin/ocamlopt t.ml -o tn && ./tn | grep -q ok"],
        ],
      } | Test,
  },
} | BuildSpec
