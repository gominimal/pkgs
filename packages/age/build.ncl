let { standaloneTest, Attrs, BuildSpec, Local, OutputBin, Source, Test, .. } = import "minimal.ncl" in
let base-build = import "../base-build/build.ncl" in
let bash-bootstrap = import "../bash-bootstrap/build.ncl" in
let diffutils = import "../diffutils/build.ncl" in
let go = import "../go/build.ncl" in
let make = import "../make/build.ncl" in
let toolchain = import "../toolchain/build.ncl" in

let glibc = import "../glibc/build.ncl" in

let version = "1.4.0" in
{
  name = "age",
  build_deps = [
    { file = "build.sh" } | Local,
    {
      url = "gs://minimal-staging-archives/FiloSottile/age/v%{version}.tar.gz",
      sha256 = "9f0d15f26b5cc6c8f5770ba7442c3d42196eb8a10f9ac136c8dae06408a74a72",
      extract = true,
      strip_prefix = "age-%{version}",
    } | Source,
    base-build,
    go,
    make,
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
    age = { glob = "usr/bin/age" } | OutputBin,
    age-keygen = { glob = "usr/bin/age-keygen" } | OutputBin,
    age-inspect = { glob = "usr/bin/age-inspect" } | OutputBin,
    age-plugin-batchpass = { glob = "usr/bin/age-plugin-batchpass" } | OutputBin,
  },

  attrs =
    {
      upstream_version = version,
      license_spdx = "BSD-3-Clause",
      source_provenance = {
        category = 'GithubRepo,
        owner = "FiloSottile",
        repo = "age",
      },
    } | Attrs,

  tests = {
    smoketest = standaloneTest "/bin/age --version",

    encrypt_decrypt =
      {
        class = 'Standalone,
        test_deps = [bash-bootstrap, diffutils],
        cmds = [
          ["/bin/bash", "-c", "echo uwu_text > plaintext"],
          ["/bin/age-keygen", "-o", "key.txt"],
          ["/bin/age", "-e", "-i", "key.txt", "-o", "ciphertext", "plaintext"],
          ["/bin/age", "-d", "-i", "key.txt", "-o", "plaintext2", "ciphertext"],
          ["/bin/diff", "-q", "plaintext", "plaintext2"],
        ],
      } | Test,
  },
} | BuildSpec
