let { subsetOf, Attrs, BuildSpec, Local, Needs, OutputBin, OutputData, OutputLib, Source, Test, .. } = import "minimal.ncl" in
let base-build = import "../base-build/build.ncl" in
let bash-bootstrap = import "../bash-bootstrap/build.ncl" in
let coreutils = import "../coreutils/build.ncl" in
let grep = import "../grep/build.ncl" in
let toolchain = import "../toolchain/build.ncl" in
let cmake = import "../cmake/build.ncl" in
let make = import "../make/build.ncl" in
let gmp = import "../gmp/build.ncl" in
let libuv = import "../libuv/build.ncl" in
let openssl = import "../openssl/build.ncl" in
let pkgconf = import "../pkgconf/build.ncl" in
let git = import "../git/build.ncl" in
let glibc = import "../glibc/build.ncl" in
let gcc-runtime = import "../gcc-runtime/build.ncl" in
let cadical = import "../cadical/build.ncl" in
let leangz = import "../leangz/build.ncl" in

let version = "4.37.1" in
{
  name = "lean",
  build_deps = [
    { file = "build.sh" } | Local,
    {
      url = "https://github.com/leanprover/lean4/archive/refs/tags/v%{version}.tar.gz",
      sha256 = "5f5bfdb0155cd36348c7f109ddd8a8600f585de61a1843c1032dcecfbeaeefed",
    } | Source,
    base-build,
    toolchain,
    cmake,
    make,
    gmp,
    libuv,
    pkgconf,
    git,
  ],
  runtime_deps = [
    glibc,
    subsetOf gcc-runtime ["libgcc", "libstdcpp"],
    gmp,
    libuv,
    # `bv_decide` shells out to the `cadical` SAT solver by name on PATH. An
    # official Lean release bundles it in `bin/`; built from source we don't
    # get one, and `bv_decide` fails with "could not execute external process
    # 'cadical'" (found building aeneas-latest). Our cadical is the latest
    # release, not the older one Lean's CMake bundles: `bv_decide` verifies
    # the solver's LRAT certificate, so a newer solver cannot make lean accept
    # a false goal. The `bv_decide` test below is a smoke test of the pair.
    # aeneas-latest's build is the real-goal coverage (see cadical/build.ncl).
    cadical,
    # `leantar`, which upstream bundles in `bin/` too. Mathlib's `lake exe cache
    # get` runs it as `<lean prefix>/bin/leantar`.
    leangz,
    # `lean` and `libleanshared.so` link libssl.so.4 / libcrypto.so.4 (lake's
    # HTTP client). Without this the binary does not START in a closure that
    # lacks openssl — `lean --version` exits 127 from the loader — which the
    # standalone test below now catches. Every session that had run lean so
    # far carried openssl through some other package, which is how it hid.
    openssl,
  ],

  needs =
    {
      dns = {},
      internet = {},
    } | Needs,

  cmd = "./build.sh",
  build_args = {
    include version,
  },

  outputs = {
    lake = { glob = "usr/bin/lake" } | OutputBin,
    leanchecker = { glob = "usr/bin/leanchecker" } | OutputBin,
    leanexport = { glob = "usr/bin/leanexport" } | OutputBin,
    leanir = { glob = "usr/bin/leanir" } | OutputBin,
    leanmake = { glob = "usr/bin/leanmake", allow_missing_interpreter = true } | OutputBin,
    leanc = { glob = "usr/bin/leanc" } | OutputBin,
    lean = { glob = "usr/bin/lean" } | OutputBin,
    libs = { glob = "usr/lib/lean/*.{a,so*}" } | OutputLib,
    includes = { glob = "usr/include/**" } | OutputData,
    lean_mk = { glob = "usr/share/lean/lean.mk" } | OutputData,
    sources = { glob = "usr/src/lean/**" } | OutputData,
    licenses = { glob = "usr/share/licenses/lean/**" } | OutputData,
    # `*.olean*`: Lean >= 4.2x ships every module as `.olean` +
    # `.olean.server` + `.olean.private`, and lean will not load a module whose
    # sidecars are missing. The plain `*.olean` glob silently dropped the other
    # two at packaging, so pkgs#605's root fix was necessary but not sufficient.
    # `.ilean` is the language-server index (small; makes `lean --server` work).
    data = { glob = "usr/lib/lean/**/*.olean*" } | OutputData,
    ilean = { glob = "usr/lib/lean/**/*.ilean" } | OutputData,
    # Compiled IR per module (`X.ir` + `X.ir.sig`). `lean` alone runs without
    # them; `lake` cannot configure a project without them (see build.sh).
    ir = { glob = "usr/lib/lean/**/*.ir" } | OutputData,
    ir_sig = { glob = "usr/lib/lean/**/*.ir.sig" } | OutputData,
    # The MODULE ROOTS — `Init.olean`, `Std.olean`, `Lean.olean`, `Lake.olean`
    # — sit directly in `usr/lib/lean/`, and `**/` requires at least one
    # directory level, so the glob above matches `.../Init/Core.olean` but
    # never `.../Init.olean`. Those roots are exactly what `import Init`
    # resolves, so without them lean cannot compile ANY file, including
    # `#eval 1+1`:
    #
    #   error: object file '/usr/lib/lean/Init.olean' of module Init does
    #   not exist
    #
    # Everything else looked right, which is what made it hard to see: 586
    # oleans ship under Init/ and Std/, and the root-level `.a`/`.so` arrive
    # via the `libs` glob above — the only absent class is the one file per
    # module that makes the rest reachable.
    module_roots = { glob = "usr/lib/lean/*.olean*" } | OutputData,
    module_root_ileans = { glob = "usr/lib/lean/*.ilean" } | OutputData,
    module_root_irs = { glob = "usr/lib/lean/*.ir" } | OutputData,
    module_root_ir_sigs = { glob = "usr/lib/lean/*.ir.sig" } | OutputData,
  },

  # The check that has now failed twice for two different missing-file
  # classes (pkgs#605: no roots; this PR: no sidecars). If lean cannot
  # compile `#eval 1+1`, it cannot compile anything, and no other output of
  # this package matters.
  tests = {
    compiles_hello =
      {
        class = 'Standalone,
        test_deps = [bash-bootstrap, coreutils],
        cmds = [
          ["/bin/bash", "-c", "printf '#eval 1+1\\n' > /tmp/t.lean && lean /tmp/t.lean"],
          ["/bin/bash", "-c", "printf 'theorem t : 1 + 1 = 2 := rfl\\n' > /tmp/u.lean && lean /tmp/u.lean"],
          # `lake` must be able to configure and build a project: this is what
          # the missing `.ir` files broke while `lean` itself still worked.
          ["/bin/bash", "-c", "mkdir -p /tmp/lk && cd /tmp/lk && printf 'import Lake\\nopen Lake DSL\\npackage t\\n@[default_target] lean_lib T\\n' > lakefile.lean && mkdir -p T && printf 'def hello := 42\\n' > T.lean && LAKE_NO_CACHE=1 HOME=/tmp/lk lake build"],
        ],
      } | Test,
    # Files that lean and lake find relative to their prefix, and the commit
    # Lake records in build traces (see build.sh).
    installation =
      {
        class = 'Standalone,
        test_deps = [bash-bootstrap, grep],
        cmds = [
          ["/bin/bash", "-c", "set -e; test -s /usr/share/lean/lean.mk; test -s /usr/src/lean/Init/Prelude.lean; test -s /usr/src/lean/lake/Lake.lean; test -x /usr/bin/leantar"],
          ["/bin/bash", "-c", "lean --githash | grep -qE '^[0-9a-f]{40}$'"],
        ],
      } | Test,
    # Export one theorem with everything it rests on, and have Lean's kernel
    # check the file. The grep comes first: for a name that does not exist,
    # leanexport 4.37 exits 0 and writes a nearly empty file, which every
    # checker accepts.
    exports_theorem =
      {
        class = 'Standalone,
        test_deps = [bash-bootstrap, grep],
        cmds = [
          ["/bin/bash", "-c", "set -e; cd /tmp; printf 'theorem two : 1 + 1 = 2 := rfl\\n' > Exp.lean; lean -o Exp.olean Exp.lean; LEAN_PATH=/tmp leanexport Exp -- two > two.ndjson; grep -q '\"two\"' two.ndjson; leanchecker --from-export two.ndjson"],
          # Without arguments leanir prints its usage; this proves it loads.
          ["/bin/bash", "-c", "out=\"$(leanir 2>&1)\"; echo \"$out\"; echo \"$out\" | grep -q '^usage: leanir '"],
        ],
      } | Test,
    # `bv_decide` end to end, against the `cadical` runtime dep. Lean bit-blasts
    # each goal to CNF, runs cadical (`--lrat --binary=true --quiet ...`), and
    # replays the LRAT certificate in its own checker, so this proves both that
    # cadical is found and that lean accepts the proofs this cadical writes.
    # Each goal reaches the SAT solver (none is closed by bv_decide's
    # preprocessing): with a fake `cadical` that prints garbage, every one of
    # them fails. `csub` is a realistic query: Aeneas's ML-KEM conditional
    # subtraction (aeneas-latest's Bvify.lean), restated on plain BitVec 32
    # so it needs no Aeneas import. It takes under a second. The second
    # command takes the SAT path: a false goal must be refuted with a
    # counterexample, not proved and not errored.
    bv_decide =
      {
        class = 'Standalone,
        test_deps = [bash-bootstrap, grep],
        cmds = [
          ["/bin/bash", "-c", "cd /tmp && printf '%s\\n' 'import Std.Tactic.BVDecide' 'theorem mul3 (x : BitVec 32) : x * 3 = x + x + x := by bv_decide' 'theorem andor (x y : BitVec 32) : (x &&& y) + (x ||| y) = x + y := by bv_decide' 'theorem mulcomm (x y : BitVec 8) : x * y = y * x := by bv_decide (config := { solverMode := .proof })' 'theorem csub (a b c2 c5 : BitVec 32) (ha : a < 3329#32) (hb : b < 3329#32) (hc2 : c2 = a + b - 3329#32) (hc5 : c5 = c2 + (3329#32 &&& (c2 >>> 16))) : c5 % 3329#32 = (a + b) % 3329#32 ∧ c5 < 3329#32 := by bv_decide' > bv.lean && lean bv.lean"],
          ["/bin/bash", "-c", "cd /tmp && printf '%s\\n' 'import Std.Tactic.BVDecide' 'theorem bad (x : BitVec 8) : x < x + 1 := by bv_decide' > cex.lean; out=\"$(lean cex.lean 2>&1)\"; echo \"$out\"; echo \"$out\" | grep -q 'The prover found a counterexample'"],
        ],
      } | Test,
  },
  attrs =
    {
      upstream_version = version,
      license_spdx = "Apache-2.0",
      source_provenance = {
        category = 'GithubRepo,
        owner = "leanprover",
        repo = "lean4",
      },
      build_cost_multiple = 3,
    } | Attrs,
} | BuildSpec
