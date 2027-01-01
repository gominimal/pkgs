let { BuildSpec, Local, OutputLib, Source, Test, .. } = import "minimal.ncl" in
let bash-bootstrap = import "../bash-bootstrap/build.ncl" in
let base-build = import "../base-build/build.ncl" in
let bc = import "../bc/build.ncl" in
let bison = import "../bison/build.ncl" in
let cpio = import "../cpio/build.ncl" in
let elfutils = import "../elfutils/build.ncl" in
let flex = import "../flex/build.ncl" in
let glibc = import "../glibc/build.ncl" in
let m4 = import "../m4/build.ncl" in
let make = import "../make/build.ncl" in
let openssl = import "../openssl/build.ncl" in
let patch = import "../patch/build.ncl" in
let perl = import "../perl/build.ncl" in
let pyelftools = import "../pyelftools/build.ncl" in
let python = import "../python/build.ncl" in
let toolchain = import "../toolchain/build.ncl" in

let version = "5.6.5" in
let kernel_version = "6.12.115" in
{
  name = "libkrunfw",

  build_deps = [
    { file = "build.sh" } | Local,
    {
      url = "https://github.com/libkrun/libkrunfw/archive/refs/tags/v%{version}.tar.gz",
      sha256 = "b1ba766982d507bce7036b25abe7382aac156b9b914f63737f3e0c8884f9610f",
      extract = true,
      strip_prefix = "libkrunfw-%{version}",
    } | Source,
    # Guest kernel source, vendored so the build is hermetic: a pre-patched
    # tree from libkrun/linux, tagged v<FULL_VERSION>-<KERNEL_VERSION>. As of
    # 5.6.5 the Makefile git-clones that tag; build.sh unpacks this archive in
    # place of the clone.
    # ⚠ `kernel_version` must match KERNEL_VERSION at the top of the Makefile
    # for the tag being pinned. build.sh checks this and fails loudly.
    #
    # sha256 is of GitHub's tag archive (codeload), verified to carry commit
    # 6db8539e5cd9a40f54408de7991e2a115fa43fd9 (the tag's target). This relies
    # on GitHub's archive bytes staying stable, as other tag-archive Sources here do.
    {
      url = "https://github.com/libkrun/linux/archive/refs/tags/v%{version}-%{kernel_version}.tar.gz",
      sha256 = "a8c515bfc34b10c022e636c9c6d06c3d1a23af42f6ae24647493342cee338cf1",
    } | Source,
    base-build,
    toolchain,
    make,
    flex,
    bison,
    m4,
    bc,
    cpio,
    elfutils,
    openssl,
    perl,
    patch,
    python,
    pyelftools,
  ],

  runtime_deps = [glibc],

  cmd = "./build.sh",
  build_args = {
    include version,
  },

  outputs = {
    libs = { glob = "usr/lib/libkrunfw.so*" } | OutputLib,
  },

  attrs = {
    upstream_version = version,
    license_spdx = "(LGPL-2.1-only AND GPL-2.0-only)",
    source_provenance = {
      category = 'GithubRepo,
      owner = "libkrun",
      repo = "libkrunfw",
    },
  },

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
              gcc -x c - -o t -lkrunfw <<'EOF'
              extern void krunfw_get_kernel(void);
              int main(void) { void *volatile p = (void *)krunfw_get_kernel; return p ? 0 : 1; }
              EOF
              ./t
            "%%
          ],
        ],
      } | Test,
  },
} | BuildSpec
