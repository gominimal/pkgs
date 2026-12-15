let { Attrs, BuildSpec, Local, OutputData, OutputLib, Source, Test, .. } = import "minimal.ncl" in
let bash-bootstrap = import "../bash-bootstrap/build.ncl" in
let base-build = import "../base-build/build.ncl" in
let toolchain = import "../toolchain/build.ncl" in
let make = import "../make/build.ncl" in
let pkgconf = import "../pkgconf/build.ncl" in
let xorgproto = import "../xorgproto/build.ncl" in

let libxcb = import "../libxcb/build.ncl" in
let glibc = import "../glibc/build.ncl" in

# Upstream's release tarball (make dist): configure and the generated sources
# are in it, so no autoreconf, util-macros or xcb-util-m4 submodule is needed
# (Wolfi builds from the git tag and needs all three).
let version = "0.3.10" in
{
  name = "xcb-util-renderutil",
  build_deps = [
    { file = "build.sh" } | Local,
    {
      # Mirror of https://xorg.freedesktop.org/archive/individual/lib/xcb-util-renderutil-0.3.10.tar.xz
      # (same sha256; its .sig verifies against Alan Coopersmith's key, see the PR).
      url = "gs://minimal-staging-archives/xcb-util-renderutil-%{version}.tar.xz",
      sha256 = "3e15d4f0e22d8ddbfbb9f5d77db43eacd7a304029bf25a6166cc63caa96d04ba",
      extract = true,
      strip_prefix = "xcb-util-renderutil-%{version}",
    } | Source,
    base-build,
    toolchain,
    make,
    pkgconf,
    xorgproto,
  ],
  runtime_deps = [
    libxcb,
    glibc,
  ],

  cmd = "./build.sh",

  outputs = {
    libs = { glob = "usr/lib/libxcb-render-util.so*" } | OutputLib,
    includes = { glob = "usr/include/xcb/**" } | OutputData,
    pkgconfigs = { glob = "usr/lib/pkgconfig/*.pc" } | OutputData,
  },

  attrs =
    {
      upstream_version = version,
      # COPYING, by text: Keith Packard's notice is HPND-sell-variant; the Jamey
      # Sharp and Ian Osgood notices are X11 (with "the names of the authors or
      # their institutions" for X11's "the name of <holder>"; no SPDX text has
      # that wording, X11 is the closest match).
      license_spdx = "HPND-sell-variant AND X11",
      # version checks: pkgmgr's custom URL+regex tier reads version_check_url /
      # version_check_regex, but minimal's Attrs contract is closed and has no such
      # attrs, so a build.ncl cannot set them; repology tracks this project by name.
      repology_project = "xcb-util-renderutil",
    } | Attrs,

  tests = {
    # Compiles against the installed header, resolves the .pc through
    # pkg-config (proves the Requires chain is in the closure) and links the
    # shared library (xorgproto: xau.pc and xdmcp.pc require xproto); no X server is needed to take a symbol's address.
    smoketest =
      {
        class = 'Standalone,
        test_deps = [bash-bootstrap, toolchain, pkgconf, xorgproto],
        cmds = [
          [
            "/usr/bin/bash",
            "-c",
            m%%"
              set -e
              gcc -x c - -o t $(pkg-config --cflags --libs xcb-renderutil) <<'EOF'
              #include <xcb/xcb_renderutil.h>
              int main(void) { void *volatile p = (void *)xcb_render_util_find_standard_format; return p ? 0 : 1; }
              EOF
              ./t
            "%%
          ],
        ],
      } | Test,
  },
} | BuildSpec
