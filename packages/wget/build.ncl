let { standaloneTest, Attrs, BuildSpec, Local, Needs, OutputBin, OutputData, Source, .. } = import "minimal.ncl" in
let base-build = import "../base-build/build.ncl" in
let toolchain = import "../toolchain/build.ncl" in
let make = import "../make/build.ncl" in
let patch = import "../patch/build.ncl" in
let pkgconf = import "../pkgconf/build.ncl" in

let glibc = import "../glibc/build.ncl" in
let libpsl = import "../libpsl/build.ncl" in
let openssl = import "../openssl/build.ncl" in
let pcre2 = import "../pcre2/build.ncl" in
let zlib = import "../zlib/build.ncl" in

let version = "1.25.0" in
{
  name = "wget",
  build_deps = [
    { file = "build.sh" } | Local,
    {
      url = "gs://minimal-staging-archives/wget-%{version}.tar.gz",
      sha256 = "766e48423e79359ea31e41db9e5c289675947a7fcf2efdcedb726ac9d0da3784",
      extract = true,
      strip_prefix = "wget-%{version}",
    } | Source,
    # Security backports for the five CVEs upstream fixed after 1.25.0 (the last
    # release, 2024-11-11). Each is a self-contained fix touching one src/ file
    # and a different file from the others, so they apply independently and in
    # any order. Cherry-picked from gitlab.com/gnuwget/wget; verified to apply
    # clean (`patch -Np1`) against the 1.25.0 tarball.
    # OpenSSL 4 removed SSLv3_client_method without defining
    # OPENSSL_NO_SSL3_METHOD, so 1.25.0's guard no longer guards: also require
    # OpenSSL < 4 (as wget already does for SSLv2 on >= 1.1.0).
    { file = "openssl4-no-sslv3.patch" } | Local,
    { file = "CVE-2026-58469.patch" } | Local,
    { file = "CVE-2026-58470.patch" } | Local,
    { file = "CVE-2026-58471.patch" } | Local,
    { file = "CVE-2026-58472.patch" } | Local,
    # CVE-2026-15146: PASV/LPSV reply address not checked against the control
    # connection's peer, so a malicious FTP server (or an HTTP redirect to one)
    # can point the data connection anywhere (SSRF). Upstream 4f85853f6418
    # (2026-07-05); Debian carries it as 1.25.0-3.
    { file = "CVE-2026-15146.patch" } | Local,
    base-build,
    toolchain,
    make,
    patch,
    pkgconf,
  ],
  runtime_deps = [
    glibc,
    libpsl,
    openssl,
    pcre2,
    zlib,
  ],
  needs =
    {
      dns = {},
      internet = {},
    } | Needs,

  cmd = "./build.sh",

  outputs = {
    wget = { glob = "usr/bin/wget" } | OutputBin,
    wgetrc = { glob = "etc/wgetrc" } | OutputData,
  },
  attrs =
    {
      upstream_version = version,
      license_spdx = "GPL-3.0-only",
      source_provenance = {
        category = 'GnuProject,
        name = "wget",
      },
    } | Attrs,

  tests = {
    smoketest = standaloneTest "/usr/bin/wget --version",
  },
} | BuildSpec
