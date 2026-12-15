let { Attrs, BuildSpec, Local, OutputData, OutputLib, Source, Test, .. } = import "minimal.ncl" in
let bash-bootstrap = import "../bash-bootstrap/build.ncl" in
let base-build = import "../base-build/build.ncl" in
let toolchain = import "../toolchain/build.ncl" in
let make = import "../make/build.ncl" in
let cmake = import "../cmake/build.ncl" in
let glibc = import "../glibc/build.ncl" in

let version = "3.2.1" in
{
  name = "libjpeg-turbo",
  build_deps = [
    { file = "build.sh" } | Local,
    {
      # https://downloads.sourceforge.net/libjpeg-turbo/libjpeg-turbo-3.2.1.tar.gz
      url = "gs://minimal-staging-archives/libjpeg-turbo-%{version}.tar.gz",
      sha256 = "c27ad72a68da151177929aa969ae773a2da5ac2af9ce946079314fdac8cece7f",
      extract = true,
      strip_prefix = "libjpeg-turbo-%{version}",
    } | Source,
    base-build,
    toolchain,
    make,
    cmake,
  ],
  runtime_deps = [
    glibc,
  ],

  cmd = "./build.sh",
  build_args = {
    include version,
  },

  outputs = {
    libs = { glob = "usr/lib/lib*.so*" } | OutputLib,

    pkgconfigs = { glob = "usr/lib/pkgconfig/**" } | OutputData,
    cmake_data = { glob = "usr/lib/cmake/**" } | OutputData,
    includes = { glob = "usr/include/**" } | OutputData,
  },
  attrs =
    {
      upstream_version = version,
      license_spdx = "IJG AND BSD-3-Clause AND Zlib",
      source_provenance = {
        category = 'GithubRepo,
        owner = "libjpeg-turbo",
        repo = "libjpeg-turbo",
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
              gcc -x c - -o t -ljpeg -lturbojpeg <<'EOF'
              #include <stdio.h>
              #include <jpeglib.h>
              #include <turbojpeg.h>
              int main(void) { struct jpeg_compress_struct c; struct jpeg_error_mgr e; c.err = jpeg_std_error(&e);
                jpeg_create_compress(&c); jpeg_destroy_compress(&c);
                tjhandle h = tjInitCompress(); if (!h) return 1; tjDestroy(h); return 0; }
              EOF
              ./t
            "%%
          ],
        ],
      } | Test,
  },
} | BuildSpec
