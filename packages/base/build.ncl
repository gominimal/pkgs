let { BuildSpec, .. } = import "minimal.ncl" in
let base-build = import "../base-build/build.ncl" in
# ps, w, uptime, top, free, pgrep, pkill, watch; killall, pstree; which: what a
# person reaches for in a box (gominimal/pkgs#1841). Each builds on base-bootstrap.
let procps-ng = import "../procps-ng/build.ncl" in
let psmisc = import "../psmisc/build.ncl" in
let which = import "../which/build.ncl" in
# What every box starts from: the build box's base (`base-build`) and the
# interactive tools a package build doesn't need (gominimal/pkgs#2031). Packages
# list `base-build` in build_deps; `base` is for boxes, stacks, runtime_deps and
# tests.
{
  name = "base",
  build_deps = [],
  runtime_deps = [
    base-build,
    procps-ng,
    psmisc,
    which,
  ],
  cmd = "",
  outputs = {},
} | BuildSpec
