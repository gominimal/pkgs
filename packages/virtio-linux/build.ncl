let { Attrs, BuildSpec, Local, OutputData, Source, Test, .. } = import "minimal.ncl" in
let coreutils = import "../coreutils/build.ncl" in
let bash-bootstrap = import "../bash-bootstrap/build.ncl" in
let base = import "../base/build.ncl" in
let bc = import "../bc/build.ncl" in
let bison = import "../bison/build.ncl" in
let elfutils = import "../elfutils/build.ncl" in
let flex = import "../flex/build.ncl" in
let m4 = import "../m4/build.ncl" in
let make = import "../make/build.ncl" in
let openssl = import "../openssl/build.ncl" in
let patch = import "../patch/build.ncl" in
let perl = import "../perl/build.ncl" in
let pkgconf = import "../pkgconf/build.ncl" in
let toolchain = import "../toolchain/build.ncl" in

let version = "6.12.123" in
{
  name = "virtio-linux",

  build_deps = [
    { file = "build.sh" } | Local,
    {
      url = "gs://minimal-staging-archives/linux-%{version}.tar.xz",
      sha256 = "392e4f76ff9c70efabf4dc6d35ed340934b8b8c58e1c02fe8e19c53d842d37d5",
      extract = true,
      strip_prefix = "linux-%{version}",
    } | Source,
    # CVE-2026-157840 (ConfusedTCP): a remote sender can make an IPv6 TCP socket
    # cache an IPv4 route, and the kernel then reads past its end. Upstream
    # 10d1066aa67c, as queued for the 6.12 stable series (stable-queue.git,
    # queue-6.12). Not in 6.12.123: drop it on the first 6.12 release that has it.
    { file = "CVE-2026-157840.patch" } | Local,
    base,
    bc,
    bison,
    elfutils,
    flex,
    m4,
    make,
    openssl,
    patch,
    perl,
    pkgconf,
    toolchain,
  ],

  cmd = "./build.sh",
  build_args = {
    include version,
  },

  outputs = {
    vmlinuz = { glob = "usr/share/virtio-linux/vmlinuz" } | OutputData,
    config = { glob = "usr/share/virtio-linux/config" } | OutputData,
    system_map = { glob = "usr/share/virtio-linux/System.map" } | OutputData,
  },

  attrs =
    {
      upstream_version = version,
      license_spdx = "GPL-2.0-only WITH Linux-syscall-note",
    } | Attrs,

  tests = {
    smoketest =
      {
        class = 'Standalone,
        test_deps = [bash-bootstrap, coreutils],
        cmds = [
          [
            "/usr/bin/bash",
            "-c",
            m%%%"
              set -e
              d=/usr/share/virtio-linux
              test -s $d/vmlinuz
              test -s $d/System.map
              [[ $(< $d/config) == *CONFIG_VIRTIO_BLK=y* ]]
              case $(uname -m) in
                aarch64) test "$(od -An -tx1 -N2 $d/vmlinuz)" = ' 1f 8b' ;;
                x86_64) test "$(od -An -c -j514 -N4 $d/vmlinuz | tr -d ' ')" = HdrS ;;
              esac
            "%%%
          ],
        ],
      } | Test,
  },
} | BuildSpec
