let { Attrs, BuildSpec, Local, OutputData, Source, Test, .. } = import "minimal.ncl" in
let base = import "../base/build.ncl" in
let bash-bootstrap = import "../bash-bootstrap/build.ncl" in
let grep = import "../grep/build.ncl" in
let toolchain = import "../toolchain/build.ncl" in
let lean = import "../lean/build.ncl" in
let cadical = import "../cadical/build.ncl" in

# lrat-catcher: imports a SAT solver's LRAT unsatisfiability certificate into
# Lean 4 as a theorem, checked by the verified LRAT checker in Lean's standard
# library. Built as a library to import, not as a Lake dependency: a file that
# does `import LRATCatcher` checks with
#   LEAN_PATH=$(< /usr/share/lrat-catcher/LEAN_PATH) lean f.lean
# Its upstream lean-toolchain must name the lean we ship (build.sh checks).
let version = "0.3.2" in
let commit = "ae17e8a3475345e87cb0f2e183cb3ce65fb263ab" in
{
  name = "lrat-catcher",
  build_deps = [
    { file = "build.sh" } | Local,
    # Tag v0.3.2: `gh api repos/leansolving/lrat-catcher/tarball/<commit>`, mirrored.
    {
      url = "gs://minimal-staging-archives/leansolving/lrat-catcher/%{commit}.tar.gz",
      sha256 = "56f015be2de99d0dad12c7808371cd0bb4f231a79c35ffa30b71038c07094f3d",
      extract = true,
      strip_prefix = "leansolving-lrat-catcher-ae17e8a",
    } | Source,
    base,
    toolchain,
  ],

  # lean (and its cadical) for the build and for every consumer.
  runtime_deps = [lean],

  cmd = "./build.sh",
  build_args = {
    include version,
  },

  outputs = {
    # Globbed from lrat-catcher/, not lib/: `**/` needs at least one
    # directory level, and the root module (lib/LRATCatcher.olean) sits
    # directly in lib/. `*.olean*` keeps the .olean.server and .olean.private
    # sidecars lean will not load a module without (packages/lean).
    oleans = { glob = "usr/lib/lean/lrat-catcher/**/*.olean*" } | OutputData,
    ileans = { glob = "usr/lib/lean/lrat-catcher/**/*.ilean" } | OutputData,
    # Compiled IR per module. The shared libraries precompileModules builds
    # are not shipped, so lean interprets lrat_reflect from its .ir; without
    # it, an imported module's code cannot run (as in aeneas-latest).
    ir = { glob = "usr/lib/lean/lrat-catcher/**/*.ir" } | OutputData,
    ir_sig = { glob = "usr/lib/lean/lrat-catcher/**/*.ir.sig" } | OutputData,
    lean_path = { glob = "usr/share/lrat-catcher/LEAN_PATH" } | OutputData,
  },

  attrs =
    {
      upstream_version = version,
      license_spdx = "MIT",
      source_provenance = {
        category = 'GithubRepo,
        owner = "leansolving",
        repo = "lrat-catcher",
      },
    } | Attrs,

  tests = {
    smoke =
      {
        class = 'Standalone,
        test_deps = [bash-bootstrap, grep, lean, cadical],
        cmds = [
          # cadical refutes a formula and writes an LRAT proof; lrat_reflect
          # turns it into a theorem.
          ["/bin/bash", "-c", "cd /tmp && printf 'p cnf 2 4\\n1 2 0\\n-1 2 0\\n1 -2 0\\n-1 -2 0\\n' > f.cnf && cadical -q --lrat --no-binary f.cnf p.lrat; test $? -eq 20 || exit 1; printf 'import LRATCatcher\\nlrat_reflect t \"f.cnf\" \"p.lrat\"\\n#check @t\\n' > ok.lean && LEAN_PATH=$(< /usr/share/lrat-catcher/LEAN_PATH) lean ok.lean"],
          # The same proof against a satisfiable formula must not give a theorem.
          ["/bin/bash", "-c", "cd /tmp && printf 'p cnf 2 4\\n1 2 0\\n-1 2 0\\n1 -2 0\\n-1 -2 0\\n' > f.cnf && cadical -q --lrat --no-binary f.cnf p.lrat; test $? -eq 20 || exit 1; printf 'p cnf 2 3\\n1 2 0\\n-1 2 0\\n1 -2 0\\n' > g.cnf && printf 'import LRATCatcher\\nlrat_reflect t \"g.cnf\" \"p.lrat\"\\n' > bad.lean; LEAN_PATH=$(< /usr/share/lrat-catcher/LEAN_PATH) lean bad.lean > out 2>&1; test $? -ne 0 && grep -q 'is false' out"],
        ],
      } | Test,
  },
} | BuildSpec
