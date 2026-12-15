let { Attrs, BuildSpec, Local, OutputBin, Source, Test, .. } = import "minimal.ncl" in
let bash-bootstrap = import "../bash-bootstrap/build.ncl" in
let base-build = import "../base-build/build.ncl" in
let go = import "../go/build.ncl" in
let glibc = import "../glibc/build.ncl" in

let version = "0.1.0" in
{
  name = "jqfmt",
  build_deps = [
    { file = "build.sh" } | Local,
    {
      url = "gs://minimal-staging-archives/noperator/jqfmt/v%{version}.tar.gz",
      sha256 = "5435c3166921ea103513d516c4d56ee00755d6b0b798f3edbdabfc06a1d98268",
      extract = true,
      strip_prefix = "jqfmt-%{version}",
    } | Source,
    base-build,
    go,
  ],

  runtime_deps = [
    glibc,
  ],

  cmd = "./build.sh",

  outputs = {
    jqfmt = { glob = "usr/bin/jqfmt" } | OutputBin,
  },
  attrs =
    {
      upstream_version = version,
      license_spdx = "MIT",
      source_provenance = {
        category = 'GithubRepo,
        owner = "noperator",
        repo = "jqfmt",
      },
    } | Attrs,

  tests = {
    smoketest =
      {
        class = 'Standalone,
        test_deps = [bash-bootstrap],
        cmds = [["/usr/bin/bash", "-c", "/usr/bin/jqfmt -h; rc=$?; [ $rc -lt 126 ]"]],
      } | Test,
  },
} | BuildSpec
