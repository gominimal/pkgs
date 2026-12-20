let { Attrs, BuildSpec, Local, OutputBin, OutputData, OutputLib, Source, Test, .. } = import "minimal.ncl" in
let base-bootstrap = import "../base-bootstrap/build.ncl" in
let make = import "../make/build.ncl" in
let patch = import "../patch/build.ncl" in
let toolchain = import "../toolchain/build.ncl" in
let glibc = import "../glibc/build.ncl" in

let version = "2.42.4" in
{
  name = "util-linux",
  build_deps = [
    { file = "build.sh" } | Local,
    # GHSA-j69r-f6qq-4874 (CWE-191, low): libblkid's GPT probe computed an
    # entry's size as ending_lba - starting_lba + 1 unsigned, so an entry that
    # ends before it starts wrapped to ~16 EiB and passed the bounds checks
    # (blkid -p / partx / lsblk and every libblkid consumer saw it). Backport
    # of master 7bb660b6e (PR #4811); not in stable/v2.42. Drop at 2.43.
    { file = "0001-libblkid-gpt-extend-partition-validation-GHSA-j69r.patch" } | Local,
    {
      url = "gs://minimal-staging-archives/util-linux-%{version}.tar.xz",
      sha256 = "fbd62a100ab7bb8746ba0661255c3c48185b1e9021507c624da01fbc696330ec"
    } | Source,
    base-bootstrap,
    make,
    patch,
    toolchain,
  ],
  runtime_deps = [
    glibc,
  ],

  cmd = "./build.sh",
  build_args = {
    include version,
  },

  outputs = {
    bins = { glob = "usr/bin/*" } | OutputBin,
    sbins = { glob = "usr/sbin/*" } | OutputBin,

    # Granular single-tool output so a consumer can `subsetOf util-linux
    # ["nsenter"]` (just the binary + glibc) instead of pulling the whole
    # ~18 MB toolset. nsenter links only libc, so no extra outputs are needed.
    nsenter = { glob = "usr/bin/nsenter" } | OutputBin,

    libblkid = { glob = "usr/lib/libblkid*.so*" } | OutputLib,
    libfdisk = { glob = "usr/lib/libfdisk*.so*" } | OutputLib,
    libmount = { glob = "usr/lib/libmount*.so*" } | OutputLib,
    libsmartcols = { glob = "usr/lib/libsmartcols*.so*" } | OutputLib,
    libuuid = { glob = "usr/lib/libuuid*.so*" } | OutputLib,
    libs = { glob = "usr/lib/lib*.{a,so*}" } | OutputLib,

    includes = { glob = "usr/include/**/*" } | OutputData,
    ltconfigs = { glob = "usr/lib/*.la" } | OutputData,
    pkgconfig = { glob = "usr/lib/pkgconfig/**/*" } | OutputData,

    completions = { glob = "usr/share/bash-completion/**/*" } | OutputData,
  },
  attrs =
    {
      upstream_version = version,
      license_spdx = "GPL-2.0-or-later AND LGPL-2.1-or-later AND BSD-3-Clause",
      source_provenance = {
        category = 'GithubRepo,
        owner = "util-linux",
        repo = "util-linux",
      },
    } | Attrs,

  tests = {
    smoketest_uuidgen =
      {
        class = 'Standalone,
        test_deps = [base-bootstrap],
        cmds = [
          ["/bin/bash", "-c", "uuidgen > uuid.txt"],
          ["/bin/bash", "-c", "grep -E '^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$' uuid.txt"],
        ],
      } | Test,

    hexdump =
      {
        class = 'Standalone,
        test_deps = [base-bootstrap],
        cmds = [
          ["/bin/bash", "-c", "echo 'ABC' > hex_test.txt"],
          ["/bin/hexdump", "-C", "hex_test.txt"],
          ["/bin/bash", "-c", "hexdump -C hex_test.txt | grep -q '41 42 43'"], # A=0x41, B=0x42, C=0x43
        ],
      } | Test,
  }
} | BuildSpec
