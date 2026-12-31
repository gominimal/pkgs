let { Attrs, BuildSpec, Local, Needs, OutputBin, Source, Test, .. } = import "minimal.ncl" in
let base-build = import "../base-build/build.ncl" in
let bash-bootstrap = import "../bash-bootstrap/build.ncl" in
let coreutils = import "../coreutils/build.ncl" in
let go = import "../go/build.ncl" in
let toolchain = import "../toolchain/build.ncl" in
let glibc = import "../glibc/build.ncl" in

let version = "3.1.7" in
{
  name = "cosign",
  build_deps = [
    { file = "build.sh" } | Local,
    {
      url = "gs://minimal-staging-archives/sigstore/cosign/v%{version}.tar.gz",
      sha256 = "e938433179f2aef9ae8a24cb26bdb06e75714d407795630e26122b9f97151b88",
      extract = true,
      strip_prefix = "cosign-%{version}",
    } | Source,
    base-build,
    go,
    toolchain,
  ],

  needs =
    {
      dns = {},
      internet = {},
    } | Needs,

  runtime_deps = [
    glibc,
  ],

  cmd = "./build.sh",
  build_args = {
    include version,
  },

  outputs = {
    cosign = { glob = "usr/bin/cosign" } | OutputBin,
  },

  attrs =
    {
      upstream_version = version,
      license_spdx = "Apache-2.0",
      repology_project = "cosign",
      source_provenance = {
        category = 'GithubRepo,
        owner = "sigstore",
        repo = "cosign",
      },
    } | Attrs,

  tests = {
    # A signed blob verifies; a changed blob or another key does not.
    sign_verify =
      {
        class = 'Standalone,
        test_deps = [bash-bootstrap, coreutils],
        cmds = [
          [
            "/bin/bash",
            "-c",
            m%"
              set -eu
              refuse() { if "$@"; then echo "accepted but must be refused: $*" >&2; exit 1; fi; }
              export HOME="$PWD" COSIGN_PASSWORD=test
              cosign generate-key-pair 2>/dev/null
              mkdir other; (cd other && cosign generate-key-pair 2>/dev/null)
              echo payload > blob
              cosign sign-blob --yes --key cosign.key --use-signing-config=false --tlog-upload=false --bundle blob.bundle blob > /dev/null
              verify() { cosign verify-blob --key "$1" --private-infrastructure --bundle blob.bundle "$2"; }
              verify cosign.pub blob
              echo tampered > bad
              refuse verify cosign.pub bad
              refuse verify other/cosign.pub blob
            "%,
          ],
        ],
      } | Test,
  },
} | BuildSpec
