let { BuildSpec, Local, OutputBin, OutputLib, Source, .. } = import "minimal.ncl" in
let { target, .. } = import "config.ncl" in
let base-bootstrap = import "../base-bootstrap/build.ncl" in
let make = import "../make/build.ncl" in
let toolchain = import "../toolchain/build.ncl" in

let glibc = import "../glibc/build.ncl" in
let gmp = import "../gmp/build.ncl" in
let mpfr = import "../mpfr/build.ncl" in

let version = "5.4.2" in
{
  name = "gawk-bootstrap",
  build_deps = [
    { file = "build.sh" } | Local,
    {
      url = "gs://minimal-staging-archives/gawk-%{version}.tar.xz",
      sha256 = "b95e4909533b5f988c6b5e5539b3b3ddf76e7d7df02ca2e5b5b7d6f62db78e6a"
    } | Source,
    base-bootstrap,
    make,
    toolchain,
  ],
  runtime_deps = [
    glibc,
    mpfr,
  ],

  cmd = "./build.sh",
  build_args = {
    include version,
  },
  # Only usr/bin/awk. packages/gawk owns every other gawk path and takes its
  # awk from here, so no box holds two copies of one path (gominimal/pkgs#973).
  outputs = {
    awk = { glob = "usr/bin/awk" } | OutputBin,
  },

  attrs = {
    upstream_version = version,
    source_provenance = {
      category = 'GnuProject,
      name = "gawk",
    },
    license_spdx = "GPL-3.0-only",
  },

  replace_on_cycle =
    {
      name = "gawk-bootstrap (prebuilt)",
      prebuilt = true,
      build_deps = [
        match {
          { arch = 'Amd64, .. } =>
            {
              # gominimal/bootstrap gen-13 object (generations/gen-13/manifest.json)
              url = "gs://minimal-bootstrap/gen-13/sha256/add1c9fe82395d4449943dfa0fa771e0934d99663eed8168e2ed92b383161c2f/gawk-bootstrap-x86_64.tar.zst",
              sha256 = "add1c9fe82395d4449943dfa0fa771e0934d99663eed8168e2ed92b383161c2f",
              extract = true,
            } | Source,
          { arch = 'Arm64, .. } =>
            {
              # gominimal/bootstrap gen-13 object (generations/gen-13/manifest.json)
              url = "gs://minimal-bootstrap/gen-13/sha256/525651d53e43df1c89ebaf0cc2785bcadbcf514d28499bbc4ad7107ece1602b5/gawk-bootstrap-aarch64.tar.zst",
              sha256 = "525651d53e43df1c89ebaf0cc2785bcadbcf514d28499bbc4ad7107ece1602b5",
              extract = true,
            } | Source,
        } target,
      ],
      runtime_deps = [
        glibc,
        gmp,
        mpfr,
      ],
      outputs = {
        usr_bin = { glob = "usr/bin/**/*" } | OutputBin,
        usr_include = { glob = "usr/include/**/*" } | OutputLib,
        usr_lib = { glob = "usr/lib/**/*" } | OutputLib,
        usr_libexec = { glob = "usr/libexec/**/*" } | OutputLib,
        usr_share = { glob = "usr/share/**/*" } | OutputLib,
      },
    } | BuildSpec,
} | BuildSpec
