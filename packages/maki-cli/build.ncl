let { subsetOf, Attrs, BuildSpec, Local, Needs, OutputBin, OutputData, Source, Test, .. } = import "minimal.ncl" in
let base = import "../base/build.ncl" in
let base-build = import "../base-build/build.ncl" in
let bash = import "../bash/build.ncl" in
let gcc-runtime = import "../gcc-runtime/build.ncl" in
let glibc = import "../glibc/build.ncl" in
let ca-certificates = import "../ca-certificates/build.ncl" in
# wasmtime-c-api-impl's build script runs cmake to install its C headers
let cmake = import "../cmake/build.ncl" in
# isahc (static-ssl) vendors and builds OpenSSL from source (perl Configure + make)
let make = import "../make/build.ncl" in
let perl = import "../perl/build.ncl" in
let rust = import "../rust/build.ncl" in
let toolchain = import "../toolchain/build.ncl" in

let version = "0.8.1" in
{
  name = "maki-cli",

  build_deps = [
    { file = "build.sh" } | Local,
    { file = "wrapper.sh" } | Local,
    {
      url = "https://github.com/tontinton/maki/archive/refs/tags/v%{version}.tar.gz",
      sha256 = "69e8c3f64f5a0fa2d0633bec46d1519514d143f270048fe895595a20d65f8514",
      extract = true,
      strip_prefix = "maki-%{version}",
    } | Source,
    base-build,
    cmake,
    make,
    perl,
    rust,
    toolchain,
  ],

  runtime_deps = [
    # usr/bin/maki is a bash wrapper around usr/libexec/maki/maki. It appends
    # the Minimal primer only when the primer file is installed and /usr/bin/min
    # is executable.
    bash,
    glibc,
    subsetOf gcc-runtime ["libgcc", "libstdcpp"],
    # isahc's vendored OpenSSL resolves the CA bundle at runtime via
    # openssl-probe, which reads the system store from /etc/ssl/certs.
    ca-certificates,
  ],

  needs =
    {
      dns = {},
      internet = {},
    } | Needs,

  cmd = "./build.sh",
  build_args = { include version },

  outputs = {
    maki = { glob = "usr/bin/maki" } | OutputBin,
    maki-real = { glob = "usr/libexec/maki/maki", allow_executable = true } | OutputData,
  },

  tests = {
    version_check =
      {
        class = 'Standalone,
        test_deps = [],
        cmds = [["maki", "--version"]],
      } | Test,
    # No primer is installed with this package, so the wrapper must pass the
    # arguments through to the real binary unchanged.
    wrapper_without_primer =
      {
        class = 'Standalone,
        test_deps = [base],
        cmds = [
          ["bash", "-c", "set -e; test ! -e /usr/share/maki/minimal/primer.md; test -x /usr/libexec/maki/maki; maki --version | grep -F %{version}"],
        ],
      } | Test,
  },

  attrs =
    {
      upstream_version = version,
      license_spdx = "MIT",
      source_provenance = {
        category = 'GithubRepo,
        owner = "tontinton",
        repo = "maki",
      },
    } | Attrs,
} | BuildSpec
