let { Attrs, BuildSpec, Local, OutputData, OutputLib, Source, Test, .. } = import "minimal.ncl" in
let bash-bootstrap = import "../bash-bootstrap/build.ncl" in
let base-build = import "../base-build/build.ncl" in
let which = import "../which/build.ncl" in
let make = import "../make/build.ncl" in
let pkgconf = import "../pkgconf/build.ncl" in
let toolchain = import "../toolchain/build.ncl" in

let elfutils = import "../elfutils/build.ncl" in
let glibc = import "../glibc/build.ncl" in
let zlib = import "../zlib/build.ncl" in

let version = "1.8.0" in
{
  name = "libbpf",

  build_deps = [
    { file = "build.sh" } | Local,
    {
      url = "https://github.com/libbpf/libbpf/archive/refs/tags/v%{version}.tar.gz",
      sha256 = "b7a1e685f90f6a63ead0dd85d053694b222975da8d09c1a966041cff6f0055ff",
      extract = true,
      strip_prefix = "libbpf-%{version}",
    } | Source,
    base-build,
    which, # the build runs `which` (gominimal/pkgs#2031)
    make,
    pkgconf,
    toolchain,
    # libbpf links libelf (elfutils) and zlib at build time; pkg-config must
    # find libelf.pc and the headers must be present in the build sandbox.
    elfutils,
    zlib,
  ],

  runtime_deps = [
    glibc,
    elfutils,
    zlib,
  ],

  cmd = "./build.sh",
  build_args = { include version },

  outputs = {
    libs = { glob = "usr/lib/libbpf*{.so*,.a}" } | OutputLib,
    headers = { glob = "usr/include/bpf/**" } | OutputData,
    pkgconfigs = { glob = "usr/lib/pkgconfig/*.pc" } | OutputData,
  },

  attrs =
    {
      upstream_version = version,
      license_spdx = "LGPL-2.1-only OR BSD-2-Clause",
      repology_project = "libbpf",
      source_provenance = {
        category = 'GithubRepo,
        owner = "libbpf",
        repo = "libbpf",
      },
    } | Attrs,

  tests = {
    smoketest =
      {
        class = 'Standalone,
        test_deps = [bash-bootstrap, toolchain],
        cmds = [
          [
            "/usr/bin/bash",
            "-c",
            m%%"
              set -e
              gcc -x c - -o t -lbpf <<'EOF'
              #include <bpf/libbpf.h>
              int main(void) { return libbpf_major_version() >= 1 && libbpf_version_string()[0] ? 0 : 1; }
              EOF
              ./t
            "%%
          ],
        ],
      } | Test,
  },
} | BuildSpec
