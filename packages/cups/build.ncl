let { subsetOf, Attrs, BuildSpec, Local, OutputData, OutputLib, Source, Test, .. } = import "minimal.ncl" in
let gcc-runtime = import "../gcc-runtime/build.ncl" in
let bash-bootstrap = import "../bash-bootstrap/build.ncl" in
let base-build = import "../base-build/build.ncl" in
let toolchain = import "../toolchain/build.ncl" in
let make = import "../make/build.ncl" in
let pkgconf = import "../pkgconf/build.ncl" in

let openssl = import "../openssl/build.ncl" in
let zlib = import "../zlib/build.ncl" in
let glibc = import "../glibc/build.ncl" in

let version = "2.4.21" in
{
  name = "cups",
  build_deps = [
    { file = "build.sh" } | Local,
    {
      url = "gs://minimal-staging-archives/cups-%{version}-source.tar.gz",
      sha256 = "7ec48cf2a818266a31f8c38cb4c986c689f7776605de83b352a55e7281bea70f",
      extract = true,
      strip_prefix = "cups-%{version}",
    } | Source,
    base-build,
    make,
    toolchain,
    pkgconf,
  ],
  runtime_deps = [
    # glibc dlopens libgcc_s.so.1 to unwind on pthread_cancel and aborts without it.
    # A dlopen is not DT_NEEDED, so missing-runtime_deps can't see it.
    subsetOf gcc-runtime ["libgcc"],
    openssl,
    zlib,
    glibc,
  ],

  cmd = "./build.sh",
  build_args = {
    include version,
  },

  outputs = {
    libs = { glob = "usr/lib/libcups*.so*" } | OutputLib,
    includes = { glob = "usr/include/cups/**" } | OutputData,
    pkgconfigs = { glob = "usr/lib/pkgconfig/*.pc" } | OutputData,
  },
  attrs =
    {
      upstream_version = version,
      license_spdx = "Apache-2.0",
      source_provenance = {
        category = 'GithubRepo,
        owner = "OpenPrinting",
        repo = "cups",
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
              gcc -x c - -o t -lcups <<'EOF'
              #include <cups/cups.h>
              #include <string.h>
              int main(void) { return strcmp(ippTagString(IPP_TAG_INTEGER), "integer") == 0 ? 0 : 1; }
              EOF
              ./t
            "%%
          ],
        ],
      } | Test,
  },
} | BuildSpec
