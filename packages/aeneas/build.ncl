# AeneasVerif/aeneas — translates Rust (via a charon .llbc) to pure functional
# models for F*/Coq/Lean/HOL4. Pinned to commit
# ab34bd28458a08c150b7cbf1873e59af74588138 (2026-10-30), whose `charon-pin`
# (7b462d9, charon 0.1.304) matches our charon and charon-ml exactly. Sourced from github tarball, mirrored to
# gs://.
#
# build.sh patches out three opam deps that aren't packaged for minimal, none of
# which affect the correctness of the generated model:
#   * core_unix  (Jane Street) — one Core_unix.mkdir_p call → stdlib Sys.mkdir.
#   * progress   (progress bar) — cosmetic; stubbed to a no-op reporter.
#   * domainslib (multicore pool) — aeneas output is deterministic; run sequential.
# The `charon` Rust binary that produces the .llbc input is a SEPARATE package
# (charon, #412) — now carried in runtime_deps so it's on PATH; this package is
# aeneas's OCaml side, which links charon-ml at build time and shells out to the
# charon binary at runtime.
let { Attrs, BuildSpec, Local, OutputBin, OutputData, Source, Test, .. } = import "minimal.ncl" in
let base-build = import "../base-build/build.ncl" in
let bash-bootstrap = import "../bash-bootstrap/build.ncl" in
let ocaml = import "../ocaml/build.ncl" in
let dune = import "../dune/build.ncl" in
let ocamlfind = import "../ocamlfind/build.ncl" in
let toolchain = import "../toolchain/build.ncl" in
let grep = import "../grep/build.ncl" in
let charon-ml = import "../charon-ml/build.ncl" in
let easy_logging = import "../easy_logging/build.ncl" in # src/dune links it directly; charon-ml moved to `logs` at 0.1.281
let charon = import "../charon/build.ncl" in
let ocamlgraph = import "../ocamlgraph/build.ncl" in
let ppx_deriving = import "../ppx_deriving/build.ncl" in
let ppx_deriving_yojson = import "../ppx_deriving_yojson/build.ncl" in
let visitors = import "../visitors/build.ncl" in
let ppxlib = import "../ppxlib/build.ncl" in
let menhir = import "../menhir/build.ncl" in
let zarith = import "../zarith/build.ncl" in
let version = "20261030" in
{
  name = "aeneas",
  build_deps = [
    { file = "build.sh" } | Local,
    {
      url = "gs://minimal-staging-archives/aeneas-%{version}.tar.gz",
      sha256 = "cbdf6ca6efc17a994172de6f2c284b3c86807601996da417a345a7791742061b",
      extract = true,
      strip_prefix = "AeneasVerif-aeneas-ab34bd2", # github sha-suffixed top-dir
    } | Source,
    base-build,
    ocaml,
    dune,
    ocamlfind,
    charon-ml,
    easy_logging,
    ocamlgraph,
    ppx_deriving,
    ppx_deriving_yojson,
    visitors,
    ppxlib,
    menhir,
    zarith,
    toolchain,
  ],
  cmd = "./build.sh",
  outputs = {
    bin = { glob = "usr/bin/aeneas" } | OutputBin,
    libs = { glob = "usr/lib/ocaml/**", allow_executable = true } | OutputData,
  },
  runtime_deps = [
    ocaml,
    zarith,
    charon-ml,
    easy_logging,
    charon,
  ],
  attrs =
    {
      upstream_version = version,
      source_provenance = {
        category = 'GithubRepo,
        owner = "AeneasVerif",
        repo = "aeneas",
      },
      license_spdx = "Apache-2.0",
    } | Attrs,
  tests = {
    runs =
      {
        class = 'Standalone,
        test_deps = [bash-bootstrap, ocaml, zarith, charon-ml, grep],
        cmds = [
          # aeneas needs a charon .llbc for real work (the Rust binary lands in a
          # later PR); here we just smoke-test that the binary links + runs.
          ["/bin/bash", "-c", "/usr/bin/aeneas --help 2>&1 | grep -qiE 'aeneas|usage|option|\\.llbc'"],
        ],
      } | Test,
  },
} | BuildSpec
