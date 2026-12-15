let { subsetOf, BuildSpec, Local, OutputData, .. } = import "minimal.ncl" in
let bash = import "../bash/build.ncl" in
let bzip2 = import "../bzip2/build.ncl" in
let coreutils = import "../coreutils/build.ncl" in
let diffutils = import "../diffutils/build.ncl" in
let file = import "../file/build.ncl" in
let findutils = import "../findutils/build.ncl" in
let gawk = import "../gawk/build.ncl" in
let grep = import "../grep/build.ncl" in
let gzip = import "../gzip/build.ncl" in
let os-release = import "../os-release/build.ncl" in
let procps-ng = import "../procps-ng/build.ncl" in
let psmisc = import "../psmisc/build.ncl" in
let sed = import "../sed/build.ncl" in
let tar = import "../tar/build.ncl" in
let tzdata = import "../tzdata/build.ncl" in
let which = import "../which/build.ncl" in
let xz = import "../xz/build.ncl" in
# The base of a package build box: what `base` has, minus the interactive tools
# (gominimal/pkgs#2031). Packages list this in `build_deps`; `base` (what a
# person's box starts from) is this plus those tools.
#
# procps-ng, psmisc and which stay in the dependency graph, with fewer outputs
# mounted. Dropping them from the graph changes the planner's cycle-breakers
# and with them every bootstrap stage's hash; mounting less does not.
#  - procps-ng: libproc2 and its headers and pkg-config file, not ps, top,
#    free, uptime, sysctl and the rest (usr/bin, usr/sbin). A few configure
#    scripts find libproc2 by pkg-config.
#  - psmisc, which: nothing.
# A build that runs one of the tools lists the package in its own build_deps.
{
  name = "base-build",
  build_deps = [
    { file = "build.sh" } | Local,
  ],
  runtime_deps = [
    bash,
    bzip2,
    coreutils,
    diffutils,
    file,
    findutils,
    gawk,
    grep,
    gzip,
    os-release,
    subsetOf procps-ng ["libs", "ltconfigs", "pkgconfigs", "includes"],
    subsetOf psmisc [],
    sed,
    tar,
    tzdata,
    subsetOf which [],
    xz,
  ],
  cmd = "build.sh",
  outputs = {
    hosts = { glob = "etc/hosts" } | OutputData,
  },
} | BuildSpec
