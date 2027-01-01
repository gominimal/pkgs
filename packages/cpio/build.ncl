let { standaloneTest, Attrs, BuildSpec, Local, OutputBin, OutputData, Source, .. } = import "minimal.ncl" in
let base-build = import "../base-build/build.ncl" in
let glibc = import "../glibc/build.ncl" in
let make = import "../make/build.ncl" in
let patch = import "../patch/build.ncl" in
let toolchain = import "../toolchain/build.ncl" in

let version = "2.15" in
{
  name = "cpio",
  build_deps = [
    { file = "build.sh" } | Local,
    # Upstream fixes that no cpio release has yet, as carried by Debian
    # (src/ only). Applied in this order.
    { file = "CVE-2026-66485.patch" } | Local,
    { file = "CVE-2026-66484.patch" } | Local,
    { file = "CVE-2026-66486.patch" } | Local,
    {
      url = "https://mirrors.kernel.org/gnu/cpio/cpio-%{version}.tar.gz",
      sha256 = "efa50ef983137eefc0a02fdb51509d624b5e3295c980aa127ceee4183455499e",
      extract = true,
      strip_prefix = "cpio-%{version}",
    } | Source,
    base-build,
    make,
    patch,
    toolchain,
  ],

  runtime_deps = [glibc],

  cmd = "./build.sh",
  build_args = {
    include version,
  },

  outputs = {
    cpio = { glob = "usr/bin/cpio" } | OutputBin,
    mans = { glob = "usr/share/man/**" } | OutputData,
  },

  attrs =
    {
      upstream_version = version,
      license_spdx = "GPL-3.0-or-later",
      source_provenance = {
        category = 'GnuProject,
        name = "cpio",
      },
    } | Attrs,

  tests = {
    smoketest = standaloneTest "/bin/cpio --version",
  },
} | BuildSpec
