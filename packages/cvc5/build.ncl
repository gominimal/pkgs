let { subsetOf, Attrs, BuildSpec, Local, OutputBin, OutputData, OutputLib, Source, Test, .. } = import "minimal.ncl" in
let base-build = import "../base-build/build.ncl" in
let procps-ng = import "../procps-ng/build.ncl" in
let bash-bootstrap = import "../bash-bootstrap/build.ncl" in
let coreutils = import "../coreutils/build.ncl" in
let grep = import "../grep/build.ncl" in
let toolchain = import "../toolchain/build.ncl" in
let cmake = import "../cmake/build.ncl" in
let make = import "../make/build.ncl" in
let ninja = import "../ninja/build.ncl" in
let python = import "../python/build.ncl" in
let py-pyparsing = import "../py-pyparsing/build.ncl" in
let symfpu = import "../symfpu/build.ncl" in
let patch = import "../patch/build.ncl" in
let gmp = import "../gmp/build.ncl" in
let gmpxx = import "../gmpxx/build.ncl" in
let libpoly = import "../libpoly/build.ncl" in
let glibc = import "../glibc/build.ncl" in
let gcc-runtime = import "../gcc-runtime/build.ncl" in

# cvc5, the SMT solver. Latest stable release. Downstream pins, for reference
# when bumping: Verus pins cvc5 1.1.2, Creusot pins 1.3.1 — both older than
# this; cvc5's SMT-LIB front end is what they drive, so the newer release is a
# drop-in for them.
let version = "1.5.0" in

# CaDiCaL: cvc5 pins its OWN CaDiCaL — branch `rel-2.1.3-elevate` of
# arminbiere/cadical, i.e. 2.1.3 plus six upstream fixes to the external
# propagator interface cvc5's SAT solver drives (FindCaDiCaL.cmake). The fleet's
# `cadical` package is 2.1.2 and ships only the `cadical` executable (no
# libcadical.a, no headers), so it can't be linked against. We build the pinned
# library here from source, statically, exactly as cvc5's own ExternalProject
# would, and pin it by COMMIT (the branch head cvc5's checksum matches) rather
# than by branch name, which can move.
let cadical_commit = "a384d221a920d473b770df6a7221f35fc5d99e90" in
{
  name = "cvc5",

  build_deps = [
    { file = "build.sh" } | Local,
    {
      url = "https://github.com/cvc5/cvc5/archive/refs/tags/cvc5-%{version}.tar.gz",
      sha256 = "3a3b2de68c7600acafa5cb11af441f0055c6d338c97ac1266a48fd4e7da9b57f",
      extract = true,
      strip_prefix = "cvc5-cvc5-%{version}",
    } | Source,
    {
      url = "https://github.com/arminbiere/cadical/archive/%{cadical_commit}.tar.gz",
      sha256 = "244f9f7ea2c9b870e94a44b28e903a3f79410201f5e8ac0b4eb2feb57422eeaa",
      extract = false,
    } | Source,
    base-build,
    procps-ng, # the build runs `sysctl` (gominimal/pkgs#2031); a subsetOf input in build_deps is not supported yet
    toolchain,
    cmake,
    # CaDiCaL's makefile.
    make,
    ninja,
    # Configure-time code generators (options, kinds, rewrite-rule DSL);
    # rw_parser.py needs pyparsing.
    python,
    py-pyparsing,
    # Header-only, compiled in; cvc5's FP theory bit-blasts through it.
    symfpu,
    # Applies cvc5's symfpu-*.patch to a copy of those headers (build.sh).
    patch,
    gmp,
    gmpxx, # src/util includes gmpxx.h (header only: nothing links libgmpxx)
    # Nonlinear real arithmetic: cylindrical algebraic coverings (`--nl-cov`),
    # ICP and exact algebraic-number models. Linked as a shared library.
    libpoly,
  ],

  runtime_deps = [
    glibc,
    gmp,
    # Shared libraries only: cvc5's public headers and cvc5Config.cmake never
    # reference LibPoly, so consumers don't need its headers.
    subsetOf libpoly ["libs"],
    subsetOf gcc-runtime ["libgcc", "libstdcpp"],
  ],

  cmd = "./build.sh",
  build_args = {
    include version,
    include cadical_commit,
  },

  outputs = {
    cvc5 = { glob = "usr/bin/cvc5" } | OutputBin,
    libs = { glob = "usr/lib/libcvc5*.so*" } | OutputLib,
    includes = { glob = "usr/include/cvc5/**" } | OutputData,
    cmake_data = { glob = "usr/lib/cmake/cvc5/**" } | OutputData,
  },

  attrs =
    {
      upstream_version = version,
      # BSD-3-Clause for cvc5 itself (COPYING); the bundled MiniSat
      # (src/prop/minisat) and the statically linked CaDiCaL are MIT. Every
      # GPL-licensed optional library (CLN, GLPK, CoCoA, Normaliz) is OFF —
      # see build.sh — so the binary is not GPL. GMP and LibPoly are both
      # LGPL-3.0-or-later and both linked dynamically; COPYING says the
      # combined work stays BSD for GMP, and lists LibPoly among the
      # libraries that do not affect cvc5's licence terms. Finite fields need
      # CoCoALib (GPL-3.0-or-later), so they are NOT in this package.
      license_spdx = "BSD-3-Clause AND MIT",
      source_provenance = {
        category = 'GithubRepo,
        owner = "cvc5",
        repo = "cvc5",
      },
      build_cost_multiple = 4,
    } | Attrs,

  tests = {
    # Actually solve things, not just --version. Each query has a unique
    # answer, and the second also checks the model.
    solve =
      {
        class = 'Standalone,
        test_deps = [bash-bootstrap, coreutils, grep],
        cmds = [
          ["/bin/bash", "-c", "cvc5 --version | head -1 | grep -Fx 'cvc5 %{version}'"],
          # The build configuration is what we meant: LibPoly in, every GPL
          # library out (so the BSD claim in license_spdx holds).
          ["/bin/bash", "-c", "c=$(cvc5 --show-config) && echo \"$c\" && echo \"$c\" | grep -Ex 'poly +: yes' && for l in cln glpk cocoa normaliz; do echo \"$c\" | grep -Ex \"$l +: no\"; done"],
          # QF_NRA sat whose only models are irrational (x = sqrt 2): needs the
          # coverings solver's algebraic numbers, i.e. LibPoly. Without it
          # cvc5 answers `unknown`.
          ["/bin/bash", "-c", "printf '(set-logic QF_NRA)\\n(declare-const x Real)\\n(assert (= (* x x) 2.0))\\n(assert (> x 0.0))\\n(check-sat)\\n' > /tmp/nra.smt2 && out=$(cvc5 /tmp/nra.smt2) && echo \"$out\" && test \"$out\" = sat"],
          # QF_NRA unsat that linearization alone does not refute: x^2 = 2 and
          # x rational-bounded to a gap containing no root.
          ["/bin/bash", "-c", "printf '(set-logic QF_NRA)\\n(declare-const x Real)\\n(assert (= (* x x) 2.0))\\n(assert (> x 1.4143))\\n(assert (< x 1.5))\\n(check-sat)\\n' > /tmp/nra2.smt2 && out=$(cvc5 --nl-cov /tmp/nra2.smt2) && echo \"$out\" && test \"$out\" = unsat"],
          # QF_BV sat: 3 is odd, hence invertible mod 2^8, so x*3 = 15 has the
          # single solution x = 5.
          ["/bin/bash", "-c", "printf '(set-logic QF_BV)\\n(set-option :produce-models true)\\n(declare-const x (_ BitVec 8))\\n(assert (= (bvmul x #x03) #x0f))\\n(check-sat)\\n(get-value (x))\\n' > /tmp/sat.smt2 && out=$(cvc5 /tmp/sat.smt2) && echo \"$out\" && test \"$out\" = \"$(printf 'sat\\n((x #b00000101))')\""],
          # QF_BV unsat: nothing is unsigned-less-than zero.
          ["/bin/bash", "-c", "printf '(set-logic QF_BV)\\n(declare-const x (_ BitVec 32))\\n(assert (bvult x #x00000000))\\n(check-sat)\\n' > /tmp/unsat.smt2 && out=$(cvc5 /tmp/unsat.smt2) && echo \"$out\" && test \"$out\" = unsat"],
          # QF_FP unsat (exercises the SymFPU bit-blaster): a + a = 4 forces
          # a = 2 exactly in binary32.
          ["/bin/bash", "-c", "printf '(set-logic QF_FP)\\n(declare-const a Float32)\\n(assert (fp.eq (fp.add RNE a a) ((_ to_fp 8 24) RNE 4.0)))\\n(assert (not (fp.eq a ((_ to_fp 8 24) RNE 2.0))))\\n(check-sat)\\n' > /tmp/fp.smt2 && out=$(cvc5 /tmp/fp.smt2) && echo \"$out\" && test \"$out\" = unsat"],
        ],
      } | Test,
  },
} | BuildSpec
