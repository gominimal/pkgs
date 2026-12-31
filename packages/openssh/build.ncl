let { Attrs, BuildSpec, Local, OutputBin, OutputData, OutputLib, Source, Test, .. } = import "minimal.ncl" in
let base-build = import "../base-build/build.ncl" in
let bash-bootstrap = import "../bash-bootstrap/build.ncl" in
let coreutils = import "../coreutils/build.ncl" in
let toolchain = import "../toolchain/build.ncl" in
let make = import "../make/build.ncl" in
let pkgconf = import "../pkgconf/build.ncl" in

let glibc = import "../glibc/build.ncl" in
let openssl = import "../openssl/build.ncl" in
let zlib = import "../zlib/build.ncl" in

let version = "10.7p2" in
{
  name = "openssh",
  build_deps = [
    { file = "build.sh" } | Local,
    {
      url = "gs://minimal-staging-archives/openssh-%{version}.tar.gz",
      sha256 = "16f91007ae0b9730bafaa2d5f2ecf085e03e815d2c4283c325b4bfbb20d12460",
      # source-hash-guard: allow 16f91007ae0b9730bafaa2d5f2ecf085e03e815d2c4283c325b4bfbb20d12460 upstream released identical tarballs as 10.7p1 and 10.7p2 (https://www.openssh.com/releasenotes.html)
      extract = true,
      # The 10.7p2 tarball unpacks to openssh-10.7p1/. Use openssh-%{version} again from the next release.
      strip_prefix = "openssh-10.7p1",
    } | Source,
    base-build,
    make,
    pkgconf,
    toolchain,
  ],
  runtime_deps = [
    glibc,
    openssl,
    zlib,
  ],

  cmd = "./build.sh",
  outputs = {
    bins = { glob = "usr/bin/**" } | OutputBin,
    sbins = { glob = "usr/sbin/**" } | OutputBin,

    etcs = { glob = "etc/ssh/**" } | OutputData,

    libexec = { glob = "usr/libexec/*" } | OutputLib,

    mans = { glob = "usr/share/man/**" } | OutputData,
  },

  attrs =
    {
      upstream_version = version,
      license_spdx = "SSH-OpenSSH AND BSD-2-Clause AND BSD-3-Clause",
      repology_project = "openssh",
      source_provenance = {
        category = 'GithubRepo,
        owner = "openssh",
        repo = "openssh-portable",
      },
    } | Attrs,

  tests = {
    # A signature verifies; a changed file, another key or another namespace does not.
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
              for k in id other; do ssh-keygen -q -t ed25519 -N '' -C '' -f $k; done
              echo "me $(cat id.pub)" > allowed
              echo "me $(cat other.pub)" > allowed-other
              echo payload > msg; echo tampered > bad
              ssh-keygen -q -Y sign -f id -n file msg
              verify() { ssh-keygen -Y verify -f "$1" -I me -n "$2" -s msg.sig < "$3"; }
              verify allowed file msg
              refuse verify allowed file bad
              refuse verify allowed-other file msg
              refuse verify allowed email msg
            "%,
          ],
        ],
      } | Test,
  },
} | BuildSpec
