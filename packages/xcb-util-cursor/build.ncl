let { Attrs, BuildSpec, Local, OutputData, OutputLib, Source, Test, .. } = import "minimal.ncl" in
let bash-bootstrap = import "../bash-bootstrap/build.ncl" in
let base-build = import "../base-build/build.ncl" in
let toolchain = import "../toolchain/build.ncl" in
let make = import "../make/build.ncl" in
let pkgconf = import "../pkgconf/build.ncl" in
let xorgproto = import "../xorgproto/build.ncl" in
let m4 = import "../m4/build.ncl" in

let libxcb = import "../libxcb/build.ncl" in
let xcb-util = import "../xcb-util/build.ncl" in
let xcb-util-image = import "../xcb-util-image/build.ncl" in
let xcb-util-renderutil = import "../xcb-util-renderutil/build.ncl" in
let glibc = import "../glibc/build.ncl" in

# Upstream's release tarball (make dist): configure and the generated sources
# are in it, so no autoreconf, util-macros or xcb-util-m4 submodule is needed
# (Wolfi builds from the git tag and needs all three).
let version = "0.1.6" in
{
  name = "xcb-util-cursor",
  build_deps = [
    { file = "build.sh" } | Local,
    {
      # Mirror of https://xorg.freedesktop.org/archive/individual/lib/xcb-util-cursor-0.1.6.tar.xz
      # (same sha256; its .sig verifies against Alan Coopersmith's key, see the PR).
      url = "gs://minimal-staging-archives/xcb-util-cursor-%{version}.tar.xz",
      sha256 = "fdeb8bd127873519be5cc70dcd0d3b5d33b667877200f9925a59fdcad8f7a933",
      extract = true,
      strip_prefix = "xcb-util-cursor-%{version}",
    } | Source,
    base-build,
    toolchain,
    make,
    pkgconf,
    xorgproto,
    m4,
  ],
  runtime_deps = [
    libxcb,
    xcb-util,
    xcb-util-image,
    xcb-util-renderutil,
    glibc,
  ],

  cmd = "./build.sh",

  outputs = {
    libs = { glob = "usr/lib/libxcb-cursor.so*" } | OutputLib,
    includes = { glob = "usr/include/xcb/**" } | OutputData,
    pkgconfigs = { glob = "usr/lib/pkgconfig/*.pc" } | OutputData,
  },

  attrs =
    {
      upstream_version = version,
      # COPYING, by text: X11 (MIT plus the "Except as contained in this notice"
      # advertising clause), with "the names of the authors or their
      # institutions" for X11's "the name of <holder>"; no SPDX text has that
      # wording, X11 is the closest match. Not MIT: MIT lacks that clause.
      license_spdx = "X11",
      # version checks: pkgmgr's custom URL+regex tier reads version_check_url /
      # version_check_regex, but minimal's Attrs contract is closed and has no such
      # attrs, so a build.ncl cannot set them; repology tracks this project by name.
      repology_project = "xcb-util-cursor",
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
              gcc -x c - -o t $(pkg-config --cflags --libs xcb-cursor) <<'EOF'
              #include <xcb/xcb_cursor.h>
              int main(void) { void *volatile p = (void *)xcb_cursor_context_new; return p ? 0 : 1; }
              EOF
              ./t
            "%%
          ],
        ],
      } | Test,
  },
} | BuildSpec
