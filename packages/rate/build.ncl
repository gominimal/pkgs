let { subsetOf, Attrs, BuildSpec, Local, OutputBin, Source, Test, .. } = import "minimal.ncl" in
let base-build = import "../base-build/build.ncl" in
let bash-bootstrap = import "../bash-bootstrap/build.ncl" in
let grep = import "../grep/build.ncl" in
let cadical = import "../cadical/build.ncl" in
let rust = import "../rust/build.ncl" in
let toolchain = import "../toolchain/build.ncl" in
let gcc-runtime = import "../gcc-runtime/build.ncl" in
let glibc = import "../glibc/build.ncl" in

# rate: a DRAT/DPR proof checker that can write the verified core as LRAT.
# The last tag is 0.3.0; this is commit 93bf524 (2022-02-07, versioned by that
# date), 16 commits later, which adds LRAT output in forward mode and fixes
# proof output for deletions of nonexistent clauses.
let version = "20220207" in
let commit = "93bf524435455ddc0b370669c17b1eb8741a026c" in
{
  name = "rate",
  build_deps = [
    { file = "build.sh" } | Local,
    # `gh api repos/krobelus/rate/tarball/<commit>`, mirrored.
    {
      url = "gs://minimal-staging-archives/krobelus/rate/%{commit}.tar.gz",
      sha256 = "71ba5683d3f997b60abfeaa375fccf51b105822ced9a0ad67d06c65cb235c686",
      extract = true,
      strip_prefix = "krobelus-rate-93bf524",
    } | Source,
    base-build,
    rust,
    toolchain,
  ],

  runtime_deps = [
    glibc,
    subsetOf gcc-runtime ["libgcc"],
  ],

  cmd = "./build.sh",

  outputs = {
    rate = { glob = "usr/bin/rate" } | OutputBin,
  },

  attrs =
    {
      upstream_version = version,
      license_spdx = "MIT",
      source_provenance = {
        category = 'GithubRepo,
        owner = "krobelus",
        repo = "rate",
      },
    } | Attrs,

  tests = {
    smoke =
      {
        class = 'Standalone,
        test_deps = [bash-bootstrap, grep, cadical],
        cmds = [
          ["/bin/bash", "-c", "printf 'p cnf 2 4\\n1 2 0\\n-1 2 0\\n1 -2 0\\n-1 -2 0\\n' > /tmp/f.cnf; cadical -q --no-binary /tmp/f.cnf /tmp/p.drat; test $? -eq 20 || exit 1; rate /tmp/f.cnf /tmp/p.drat > /tmp/out 2>&1; grep -qx 's VERIFIED' /tmp/out"],
          ["/bin/bash", "-c", "printf 'p cnf 2 4\\n1 2 0\\n-1 2 0\\n1 -2 0\\n-1 -2 0\\n' > /tmp/f.cnf; cadical -q --no-binary /tmp/f.cnf /tmp/p.drat; test $? -eq 20 || exit 1; printf 'p cnf 2 3\\n1 2 0\\n-1 2 0\\n1 -2 0\\n' > /tmp/g.cnf; rate /tmp/g.cnf /tmp/p.drat > /tmp/out 2>&1; ! grep -qx 's VERIFIED' /tmp/out && grep -q 'NOT VERIFIED' /tmp/out"],
        ],
      } | Test,
  },
} | BuildSpec
