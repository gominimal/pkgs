# sim642/ppx_deriving_hash — ppx_deriving plugin generating hash functions
# ([@@deriving hash]). charon-ml's generated types use it.
let { Attrs, BuildSpec, Local, OutputData, Source, Test, .. } = import "minimal.ncl" in
let base = import "../base/build.ncl" in
let base-build = import "../base-build/build.ncl" in
let ocaml = import "../ocaml/build.ncl" in
let dune = import "../dune/build.ncl" in
let ppx_deriving = import "../ppx_deriving/build.ncl" in
let ppxlib = import "../ppxlib/build.ncl" in
let toolchain = import "../toolchain/build.ncl" in
let ocamlfind = import "../ocamlfind/build.ncl" in
let grep = import "../grep/build.ncl" in
let coreutils = import "../coreutils/build.ncl" in
let version = "0.1.5" in
{
  name = "ppx_deriving_hash",
  build_deps = [
    { file = "build.sh" } | Local,
    {
      url = "https://github.com/sim642/ppx_deriving_hash/archive/refs/tags/%{version}.tar.gz",
      sha256 = "3f1d7ba35b1e60b8189e327205827ebe86c456a1d786c193de73c99cbae18a55",
      extract = true,
      strip_prefix = "ppx_deriving_hash-%{version}",
    } | Source,
    base-build,
    ocaml,
    dune,
    ppx_deriving,
    ppxlib,
    toolchain,
  ],
  cmd = "./build.sh",
  outputs = {
    ppx_deriving_hash = { glob = "usr/lib/ocaml/ppx_deriving_hash/**", allow_executable = true } | OutputData,
  },
  runtime_deps = [ocaml, ppx_deriving, ppxlib],
  attrs =
    {
      upstream_version = version,
      source_provenance = { category = 'GithubRepo, owner = "sim642", repo = "ppx_deriving_hash" },
      license_spdx = "MIT",
    } | Attrs,
  tests = {
    findlib_resolve =
      {
        class = 'Standalone,
        test_deps = [base, ocaml, ocamlfind, toolchain, grep, coreutils],
        cmds = [
          ["/bin/bash", "-c", "OCAMLPATH=/usr/lib/ocaml /usr/bin/ocamlfind query ppx_deriving_hash | grep -q /usr/lib/ocaml"],
        ],
      } | Test,
  },
} | BuildSpec
