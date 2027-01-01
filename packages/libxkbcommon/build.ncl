let { Attrs, BuildSpec, Local, OutputData, OutputLib, Source, Test, .. } = import "minimal.ncl" in
let bash-bootstrap = import "../bash-bootstrap/build.ncl" in
let base-build = import "../base-build/build.ncl" in
let toolchain = import "../toolchain/build.ncl" in
let meson = import "../meson/build.ncl" in
let ninja = import "../ninja/build.ncl" in
let pkgconf = import "../pkgconf/build.ncl" in
let bison = import "../bison/build.ncl" in
let m4 = import "../m4/build.ncl" in

let libxcb = import "../libxcb/build.ncl" in
let libxml2 = import "../libxml2/build.ncl" in
let xorgproto = import "../xorgproto/build.ncl" in
let glibc = import "../glibc/build.ncl" in

let version = "1.13.3" in
{
  name = "libxkbcommon",
  build_deps = [
    { file = "build.sh" } | Local,
    {
      url = "gs://minimal-staging-archives/xkbcommon/libxkbcommon/xkbcommon-%{version}.tar.gz",
      sha256 = "b50339154ec5351fe985cfa874cd3367e1e656b2688a1f23f3ed856fbb94d6f2",
      extract = true,
      strip_prefix = "libxkbcommon-xkbcommon-%{version}",
    } | Source,
    base-build,
    meson,
    ninja,
    pkgconf,
    toolchain,
    bison,
    m4,
    libxcb,
    libxml2,
    xorgproto,
  ],
  runtime_deps = [
    libxcb,
    libxml2,
    glibc,
  ],

  cmd = "./build.sh",

  outputs = {
    libs = { glob = "usr/lib/libxkbcommon*.so*" } | OutputLib,
    includes = { glob = "usr/include/**" } | OutputData,
    pkgconfigs = { glob = "usr/lib/pkgconfig/*.pc" } | OutputData,
  },

  attrs =
    {
      upstream_version = version,
      license_spdx = "MIT",
      source_provenance = {
        category = 'GithubRepo,
        owner = "xkbcommon",
        repo = "libxkbcommon",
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
              gcc -x c - -o t -lxkbcommon -lxkbcommon-x11 <<'EOF'
              #include <xkbcommon/xkbcommon.h>
              #include <xkbcommon/xkbcommon-x11.h>
              int main(void) { struct xkb_context *c = xkb_context_new(XKB_CONTEXT_NO_DEFAULT_INCLUDES); if (!c) return 1;
                xkb_context_unref(c); void *volatile p = (void *)xkb_x11_setup_xkb_extension; return p ? 0 : 1; }
              EOF
              ./t
            "%%
          ],
        ],
      } | Test,
  },
} | BuildSpec
