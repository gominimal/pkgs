let { standaloneTest, Attrs, BuildSpec, Local, OutputBin, OutputData, Source, Test, .. } = import "minimal.ncl" in
let attr = import "../attr/build.ncl" in
let base-build = import "../base-build/build.ncl" in
let bash-bootstrap = import "../bash-bootstrap/build.ncl" in
let coreutils = import "../coreutils/build.ncl" in
let diffutils = import "../diffutils/build.ncl" in
let make = import "../make/build.ncl" in
let toolchain = import "../toolchain/build.ncl" in

let version = "2.8.1" in
{
  name = "patch",
  build_deps = [
    { file = "build.sh" } | Local,
    {
      url = "gs://minimal-staging-archives/patch-%{version}.tar.xz",
      sha256 = "3240c7959c5347c8ed347e3c4201c0337bf4240d5cf09d68889e58eeaba30e17"
    } | Source,
    base-build,
    make,
    toolchain,
  ],
  runtime_deps = [
    attr,
  ],

  cmd = "./build.sh",
  # build.sh names the tarball from this, so a version bump can't leave a
  # stale or mangled filename behind (pkgs#1023: 2.8 -> "2.8.1.1").
  build_args = {
    include version,
  },
  outputs = {
    patch = { glob = "usr/bin/patch" } | OutputBin,
    mans = { glob = "usr/share/man/**" } | OutputData,
  },

  attrs =
    {
      upstream_version = version,
      license_spdx = "GPL-3.0-only",
      repology_project = "patch",
      source_provenance = {
        category = 'GnuProject,
        name = "patch",
      },
    } | Attrs,

  tests = {
    smoketest = standaloneTest "/bin/patch --version",

    diff_and_apply =
      {
        class = 'Standalone,
        test_deps = [bash-bootstrap, coreutils, diffutils],
        cmds = [
          ["/bin/bash", "-c", "echo 'line1\nline2\nline3' > original.txt"],
          ["/bin/bash", "-c", "echo 'line1\nmodified line\nline3' > modified.txt"],
          ["/bin/bash", "-c", "diff -u original.txt modified.txt > changes.patch || true"], # files differ
          ["/bin/bash", "-c", "cp original.txt original_copy.txt"],
          ["/bin/patch", "original_copy.txt", "changes.patch"],
          ["/bin/diff", "-q", "original_copy.txt", "modified.txt"], # files match
        ],
      } | Test,
  },
} | BuildSpec
