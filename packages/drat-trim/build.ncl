let { Attrs, BuildSpec, Local, OutputBin, Source, Test, .. } = import "minimal.ncl" in
let base-build = import "../base-build/build.ncl" in
let bash-bootstrap = import "../bash-bootstrap/build.ncl" in
let grep = import "../grep/build.ncl" in
let cadical = import "../cadical/build.ncl" in
let toolchain = import "../toolchain/build.ncl" in
let glibc = import "../glibc/build.ncl" in

# drat-trim: checks DRAT proofs of unsatisfiability and can emit LRAT.
# No release since v05.22.2023; this is commit 2e3b2dc, dated 2024-11-25
# (versioned by that date). It prints its verdict after a carriage return
# (`\rs VERIFIED`), hence the tests' patterns.
let version = "20241125" in
let commit = "2e3b2dc0ecf938addbd779d42877b6ed69d9a985" in
{
  name = "drat-trim",
  build_deps = [
    { file = "build.sh" } | Local,
    # `gh api repos/marijnheule/drat-trim/tarball/<commit>`, mirrored.
    {
      url = "gs://minimal-staging-archives/marijnheule/drat-trim/%{commit}.tar.gz",
      sha256 = "57e7e808335350382cadecde571f5d46ff8cc483ca8f4dcb3f60f16161813c16",
      extract = true,
      strip_prefix = "marijnheule-drat-trim-2e3b2dc",
    } | Source,
    base-build,
    toolchain,
  ],

  runtime_deps = [glibc],

  cmd = "./build.sh",

  outputs = {
    drat-trim = { glob = "usr/bin/drat-trim" } | OutputBin,
  },

  attrs =
    {
      upstream_version = version,
      license_spdx = "MIT",
      source_provenance = {
        category = 'GithubRepo,
        owner = "marijnheule",
        repo = "drat-trim",
      },
    } | Attrs,

  tests = {
    smoke =
      {
        class = 'Standalone,
        test_deps = [bash-bootstrap, grep, cadical],
        cmds = [
          ["/bin/bash", "-c", "printf 'p cnf 2 4\\n1 2 0\\n-1 2 0\\n1 -2 0\\n-1 -2 0\\n' > /tmp/f.cnf; cadical -q --no-binary /tmp/f.cnf /tmp/p.drat; test $? -eq 20 || exit 1; drat-trim /tmp/f.cnf /tmp/p.drat > /tmp/out 2>&1; grep -q 's VERIFIED$' /tmp/out && ! grep -q 'NOT VERIFIED' /tmp/out"],
          ["/bin/bash", "-c", "printf 'p cnf 2 4\\n1 2 0\\n-1 2 0\\n1 -2 0\\n-1 -2 0\\n' > /tmp/f.cnf; cadical -q --no-binary /tmp/f.cnf /tmp/p.drat; test $? -eq 20 || exit 1; printf 'p cnf 2 3\\n1 2 0\\n-1 2 0\\n1 -2 0\\n' > /tmp/g.cnf; drat-trim /tmp/g.cnf /tmp/p.drat > /tmp/out 2>&1; grep -q 'NOT VERIFIED' /tmp/out"],
        ],
      } | Test,
  },
} | BuildSpec
