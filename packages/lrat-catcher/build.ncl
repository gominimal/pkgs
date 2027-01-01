let { Attrs, BuildSpec, Local, OutputData, Source, Test, .. } = import "minimal.ncl" in
let base-build = import "../base-build/build.ncl" in
let bash-bootstrap = import "../bash-bootstrap/build.ncl" in
let grep = import "../grep/build.ncl" in
let toolchain = import "../toolchain/build.ncl" in
let lean = import "../lean/build.ncl" in
let cadical = import "../cadical/build.ncl" in

# lrat-catcher: imports a SAT solver's LRAT unsatisfiability certificate into
# Lean 4 as a theorem, checked by the verified LRAT checker in Lean's standard
# library. Built as a library to import, not as a Lake dependency: a file that
# does `import LRATCatcher` checks with
#   LEAN_PATH=$(cat /usr/share/lrat-catcher/LEAN_PATH) lean f.lean
# Its upstream lean-toolchain must name the same Lean minor release as the lean
# we ship; the patch release may differ (build.sh checks).
let version = "0.4.0" in
let commit = "6b1b7ded2d3c36a3f04a07611fb59752097e384e" in
{
  name = "lrat-catcher",
  build_deps = [
    { file = "build.sh" } | Local,
    # Tag v0.4.0: `gh api repos/leansolving/lrat-catcher/tarball/<commit>`, mirrored.
    {
      url = "gs://minimal-staging-archives/leansolving/lrat-catcher/%{commit}.tar.gz",
      sha256 = "76d9d53c20120755f0477182dd7124d7643c8faa7f8bd69bd1ceb59223d27d38",
      extract = true,
      strip_prefix = "leansolving-lrat-catcher-6b1b7de",
    } | Source,
    base-build,
    toolchain,
  ],

  # lean (and its cadical) for the build and for every consumer.
  runtime_deps = [lean],

  cmd = "./build.sh",
  build_args = {
    include version,
  },

  outputs = {
    # Everything lake writes to .lake/build/lib/lean (build.sh drops its
    # traces, hashes and precompileModules' .so files): .olean and .ilean per module, plus the .ir files
    # lean interprets lrat_reflect from where the toolchain writes them.
    # Globbed from lrat-catcher/, not lib/: `**/` needs at least one
    # directory level, and the root module (lib/LRATCatcher.olean) sits
    # directly in lib/.
    lib = { glob = "usr/lib/lean/lrat-catcher/**/*" } | OutputData,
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
