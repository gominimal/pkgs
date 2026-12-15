let { Attrs, BuildSpec, Local, OutputBin, Source, Test, .. } = import "minimal.ncl" in
let base = import "../base/build.ncl" in
let base-build = import "../base-build/build.ncl" in
let bash-bootstrap = import "../bash-bootstrap/build.ncl" in
let grep = import "../grep/build.ncl" in
let cadical = import "../cadical/build.ncl" in
let toolchain = import "../toolchain/build.ncl" in
let make = import "../make/build.ncl" in
let glibc = import "../glibc/build.ncl" in
let xz = import "../xz/build.ncl" in

# lrat-trim: trims and checks LRAT proofs of unsatisfiability (the format
# cadical --lrat writes). Upstream's last release is 0.2.0 (2023); this is
# commit 4231949 (2026-11-04), whose lrat-trim.c says 0.2.1-rc3.
let version = "0.2.1-rc3" in
let commit = "423194927df747528d5b7364806b5b77b2660c12" in
{
  name = "lrat-trim",
  build_deps = [
    { file = "build.sh" } | Local,
    # `gh api repos/arminbiere/lrat-trim/tarball/<commit>`, mirrored.
    {
      url = "gs://minimal-staging-archives/arminbiere/lrat-trim/%{commit}.tar.gz",
      sha256 = "6f9daaed3278e892368529cdf56307e91c0ada8b56d0e2a6372f5c05c1f4b174",
      extract = true,
      strip_prefix = "arminbiere-lrat-trim-4231949",
    } | Source,
    base-build,
    toolchain,
    make,
  ],

  runtime_deps = [
    glibc,
    # A path ending in .xz is read through popen("xz -d -c <path>"), which
    # needs xz and /bin/sh (base).
    base,
    xz,
  ],

  cmd = "./build.sh",
  build_args = {
    include version,
  },

  outputs = {
    lrat-trim = { glob = "usr/bin/lrat-trim" } | OutputBin,
  },

  attrs =
    {
      upstream_version = version,
      license_spdx = "MIT",
      source_provenance = {
        category = 'GithubRepo,
        owner = "arminbiere",
        repo = "lrat-trim",
      },
    } | Attrs,

  tests = {
    smoke =
      {
        class = 'Standalone,
        test_deps = [bash-bootstrap, grep, cadical],
        cmds = [
          ["/bin/bash", "-c", "test \"$(lrat-trim --version)\" = '%{version}'"],
          # cadical refutes a formula and writes an LRAT proof; lrat-trim checks
          # it (exit 20 is its success, as for UNSAT).
          ["/bin/bash", "-c", "printf 'p cnf 2 4\\n1 2 0\\n-1 2 0\\n1 -2 0\\n-1 -2 0\\n' > /tmp/f.cnf; cadical -q --lrat --no-binary /tmp/f.cnf /tmp/p.lrat; test $? -eq 20 || exit 1; lrat-trim /tmp/f.cnf /tmp/p.lrat > /tmp/out; test $? -eq 20 && grep -qx 's VERIFIED' /tmp/out"],
          # The same proof against a formula missing a clause must not verify.
          ["/bin/bash", "-c", "printf 'p cnf 2 4\\n1 2 0\\n-1 2 0\\n1 -2 0\\n-1 -2 0\\n' > /tmp/f.cnf; cadical -q --lrat --no-binary /tmp/f.cnf /tmp/p.lrat; test $? -eq 20 || exit 1; printf 'p cnf 2 3\\n1 2 0\\n-1 2 0\\n1 -2 0\\n' > /tmp/g.cnf; lrat-trim /tmp/g.cnf /tmp/p.lrat > /tmp/out 2>&1; test $? -ne 20 && ! grep -qx 's VERIFIED' /tmp/out"],
          # An xz-compressed proof is read through xz.
          ["/bin/bash", "-c", "printf 'p cnf 2 4\\n1 2 0\\n-1 2 0\\n1 -2 0\\n-1 -2 0\\n' > /tmp/f.cnf; cadical -q --lrat --no-binary /tmp/f.cnf /tmp/q.lrat; test $? -eq 20 || exit 1; xz /tmp/q.lrat || exit 1; lrat-trim /tmp/f.cnf /tmp/q.lrat.xz > /tmp/out; test $? -eq 20 && grep -qx 's VERIFIED' /tmp/out"],
        ],
      } | Test,
  },
} | BuildSpec
