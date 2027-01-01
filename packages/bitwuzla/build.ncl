let { subsetOf, Attrs, BuildSpec, Local, OutputBin, OutputData, OutputLib, Source, Test, .. } =
  import "minimal.ncl"
in
let base-build = import "../base-build/build.ncl" in
let bash-bootstrap = import "../bash-bootstrap/build.ncl" in
let grep = import "../grep/build.ncl" in
let toolchain = import "../toolchain/build.ncl" in
let meson = import "../meson/build.ncl" in
let ninja = import "../ninja/build.ncl" in
let pkgconf = import "../pkgconf/build.ncl" in
let patch = import "../patch/build.ncl" in
let gmp = import "../gmp/build.ncl" in
# gmpxx.h and libgmpxx: gmp is built --disable-cxx because it is in gcc's
# build graph, so its C++ interface is the gmpxx package.
let gmpxx = import "../gmpxx/build.ncl" in
let mpfr = import "../mpfr/build.ncl" in
let gcc-runtime = import "../gcc-runtime/build.ncl" in
let glibc = import "../glibc/build.ncl" in

let version = "0.11.1" in
# Bitwuzla builds three libraries from its own Meson wraps
# (subprojects/*.wrap), each pinned there by version and, for the archives, by
# sha256. They are statically linked into libbitwuzla, so they are named here
# rather than left for someone to discover:
#   CaDiCaL  bitwuzla carries two patches to it (subprojects/packagefiles/
#            cadical). Against an unpatched CaDiCaL (our `cadical` package)
#            bitwuzla's meson.build turns off the ADC SAT propagator and its SAT
#            decision heuristics, so this would no longer be the solver
#            upstream releases. Hence the bundled copy.
#   SymFPU   the same commit as our `symfpu` 1.2.0 (40bdec00), plus two
#            bitwuzla patches fixing small floating-point formats. Same reason.
#   mimalloc the allocator upstream's release binaries use (speed only).
let cadical = "3.0.1" in
let symfpu = "1.2.0" in
let mimalloc = "2.5.2" in
{
  name = "bitwuzla",
  build_deps = [
    { file = "build.sh" } | Local,
    {
      url = "https://github.com/bitwuzla/bitwuzla/archive/refs/tags/%{version}.tar.gz",
      sha256 = "592d0b33ac73f817df6a394b00d3483a2d3424f86527dc0caed5b7f5c23578fb",
      extract = true,
      strip_prefix = "bitwuzla-%{version}",
    } | Source,
    # sha256 as in bitwuzla's subprojects/cadical.wrap (meson checks it again).
    {
      url = "https://github.com/arminbiere/cadical/archive/rel-%{cadical}.tar.gz",
      sha256 = "0a8ea563b5a25f5aa064634814edab45cc0e45111ea0f5d412a565f806fd7e11",
      extract = false,
    } | Source,
    # The tag our symfpu package pins; it is commit 40bdec00, the revision in
    # bitwuzla's subprojects/symfpu.wrap (build.sh checks the wrap still says so).
    {
      url = "https://github.com/martin-cs/symfpu/archive/refs/tags/symfpu-%{symfpu}-dual-license.tar.gz",
      sha256 = "0026c726b52e795d5732c642f0a78b0ec005fd070ba2fa6ca47ade311d37e28c",
      extract = false,
    } | Source,
    # sha256 as in bitwuzla's subprojects/mimalloc.wrap (meson checks it again).
    {
      url = "https://github.com/microsoft/mimalloc/archive/refs/tags/v%{mimalloc}.tar.gz",
      sha256 = "5cf9d2a10fae5551b764e888a623da411c6c6beb0221b847f83492ab1932bdab",
      extract = false,
    } | Source,
    base-build,
    toolchain,
    meson,
    ninja,
    pkgconf,
    patch,
    gmp,
    gmpxx,
    mpfr,
  ],

  runtime_deps = [
    glibc,
    subsetOf gcc-runtime ["libgcc", "libstdcpp"],
    gmp,
    gmpxx,
    mpfr,
  ],

  cmd = "./build.sh",
  build_args = {
    include version,
    include cadical,
    include symfpu,
    include mimalloc,
  },

  outputs = {
    bitwuzla = { glob = "usr/bin/bitwuzla" } | OutputBin,
    lib = { glob = "usr/lib/libbitwuzla*.so*" } | OutputLib,
    headers = { glob = "usr/include/bitwuzla/**" } | OutputData,
    pkgconfig = { glob = "usr/lib/pkgconfig/bitwuzla.pc" } | OutputData,
  },

  attrs =
    {
      upstream_version = version,
      # Bitwuzla, CaDiCaL and mimalloc are MIT; SymFPU is offered as
      # BSD-3-Clause OR GPL-3.0 and taken under BSD-3-Clause.
      license_spdx = "MIT AND BSD-3-Clause",
      source_provenance = {
        category = 'GithubRepo,
        owner = "bitwuzla",
        repo = "bitwuzla",
      },
    } | Attrs,

  tests = {
    smoke =
      {
        class = 'Standalone,
        test_deps = [bash-bootstrap, grep],
        cmds = [
          ["/bin/bash", "-c", "bitwuzla --version | grep -qx '%{version}'"],
          # Bit-vectors: x + 1 = 0 has the model x = #xff (printed in binary by default).
          ["/bin/bash", "-c", "printf '(set-logic QF_BV)(set-option :produce-models true)(declare-const x (_ BitVec 8))(assert (= (bvadd x #x01) #x00))(check-sat)(get-value (x))' > /tmp/bv.smt2 && bitwuzla /tmp/bv.smt2 > /tmp/bv.out && grep -qx sat /tmp/bv.out && grep -qx '((x #b11111111))' /tmp/bv.out"],
          # ...and x + 1 = x has none.
          ["/bin/bash", "-c", "printf '(set-logic QF_BV)(declare-const x (_ BitVec 8))(assert (= (bvadd x #x01) x))(check-sat)' > /tmp/u.smt2 && test \"$(bitwuzla /tmp/u.smt2)\" = unsat"],
          # Floating point goes through SymFPU: a Float16 x with x + x = 1.0
          # must be 0.5, and no Float32 is strictly between 1.0 and its successor.
          ["/bin/bash", "-c", "printf '(set-logic QF_FP)(declare-const x (_ FloatingPoint 5 11))(assert (fp.eq (fp.add RNE x x) ((_ to_fp 5 11) RNE 1.0)))(assert (not (fp.eq x ((_ to_fp 5 11) RNE 0.5))))(check-sat)' > /tmp/fp.smt2 && test \"$(bitwuzla /tmp/fp.smt2)\" = unsat"],
        ],
      } | Test,
  },
} | BuildSpec
