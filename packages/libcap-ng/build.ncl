let { Attrs, BuildSpec, Local, OutputBin, OutputData, OutputLib, Source, Test, .. } = import "minimal.ncl" in
let autoconf = import "../autoconf/build.ncl" in
let automake = import "../automake/build.ncl" in
let base-build = import "../base-build/build.ncl" in
let bash-bootstrap = import "../bash-bootstrap/build.ncl" in
let coreutils = import "../coreutils/build.ncl" in
let grep = import "../grep/build.ncl" in
let libtool = import "../libtool/build.ncl" in
let linux_headers = import "../linux_headers/build.ncl" in
let m4 = import "../m4/build.ncl" in
let make = import "../make/build.ncl" in
let perl = import "../perl/build.ncl" in
let pkgconf = import "../pkgconf/build.ncl" in
let toolchain = import "../toolchain/build.ncl" in
let glibc = import "../glibc/build.ncl" in

let version = "1.0" in
{
  name = "libcap-ng",
  build_deps = [
    { file = "build.sh" } | Local,
    {
      url = "https://github.com/stevegrubb/libcap-ng/archive/refs/tags/v%{version}.tar.gz",
      sha256 = "c6d1d1bff16023846300bf73b6b06339a1c0753a9c0557500bc3d71e7764f865",
      extract = true,
      strip_prefix = "libcap-ng-%{version}",
    } | Source,
    autoconf,
    automake,
    base-build,
    libtool,
    linux_headers,
    m4,
    make,
    perl,
    pkgconf,
    toolchain,
  ],
  runtime_deps = [
    glibc,
  ],

  cmd = "./build.sh",

  outputs = {
    pscap = { glob = "usr/bin/pscap" } | OutputBin,
    netcap = { glob = "usr/bin/netcap" } | OutputBin,
    filecap = { glob = "usr/bin/filecap" } | OutputBin,
    libs = { glob = "usr/lib/libcap-ng.so*" } | OutputLib,
    libdrop_ambient = { glob = "usr/lib/libdrop_ambient.so*" } | OutputLib,
    includes = { glob = "usr/include/**" } | OutputData,
    pkgconfig = { glob = "usr/lib/pkgconfig/libcap-ng.pc" } | OutputData,
    mans = { glob = "usr/share/man/**" } | OutputData,
  },

  attrs =
    {
      upstream_version = version,
      license_spdx = "GPL-2.0-or-later AND LGPL-2.1-or-later",
      source_provenance = {
        category = 'GithubRepo,
        owner = "stevegrubb",
        repo = "libcap-ng",
      },
    } | Attrs,

  tests = {
    link_and_run =
      {
        class = 'Standalone,
        test_deps = [bash-bootstrap, toolchain, coreutils, grep],
        cmds = [
          [
            "/bin/bash",
            "-c",
            m%"
          cat > test_capng.c << 'EOF'
#include <stdio.h>
#include <cap-ng.h>

int main(void) {
    capng_clear(CAPNG_SELECT_BOTH);

    capng_type_t type = CAPNG_EFFECTIVE;
    int has_cap = capng_have_capability(type, CAP_CHOWN);
    printf("CAP_CHOWN after clear: %d\n", has_cap);

    capng_update(CAPNG_ADD, CAPNG_EFFECTIVE, CAP_CHOWN);
    has_cap = capng_have_capability(type, CAP_CHOWN);
    printf("CAP_CHOWN after add: %d\n", has_cap);

    if (has_cap != 1) {
        fprintf(stderr, "expected CAP_CHOWN to be set\n");
        return 1;
    }

    printf("OK\n");
    return 0;
}
EOF
          gcc test_capng.c -o test_capng -lcap-ng
          ./test_capng | grep -q "^OK$"
        "%
          ],
        ],
      } | Test,
    pscap_runs =
      {
        class = 'Standalone,
        test_deps = [bash-bootstrap],
        cmds = [
          # pscap's usage() prints this line and exits 1 for any unknown argument
          # (utils/pscap.c); the output does not depend on the sandbox's processes.
          ["/bin/bash", "-c", "out=$(pscap --help 2>&1); rc=$?; echo \"$out\"; [[ $rc == 1 && $out == 'usage: pscap [-a] [-p pid] [--tree]' ]]"],
        ],
      } | Test,
  },
} | BuildSpec
