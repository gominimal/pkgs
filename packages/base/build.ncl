let { BuildSpec, Local, OutputData, .. } = import "minimal.ncl" in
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
# ps, w, uptime, top, free, pgrep, pkill, watch; killall, pstree; which: what a
# person reaches for in a box (gominimal/pkgs#1841). Each builds on base-bootstrap.
let procps-ng = import "../procps-ng/build.ncl" in
let psmisc = import "../psmisc/build.ncl" in
let sed = import "../sed/build.ncl" in
let tar = import "../tar/build.ncl" in
let tzdata = import "../tzdata/build.ncl" in
let which = import "../which/build.ncl" in
let xz = import "../xz/build.ncl" in
{
  name = "base",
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
    procps-ng,
    psmisc,
    sed,
    tar,
    tzdata,
    which,
    xz,
  ],
  cmd = "build.sh",
  outputs = {
    hosts = { glob = "etc/hosts" } | OutputData,
  },
} | BuildSpec
