let { subsetOf, Attrs, BuildSpec, Local, Needs, OutputBin, OutputData, Source, Test, .. } = import "minimal.ncl" in
let base = import "../base/build.ncl" in
let bash-bootstrap = import "../bash-bootstrap/build.ncl" in
let ca-certificates = import "../ca-certificates/build.ncl" in
let python = import "../python/build.ncl" in
let toolchain = import "../toolchain/build.ncl" in
let uv = import "../uv/build.ncl" in

# Hermes Agent: installed from the tagged source tree into the private prefix
# usr/libexec/hermes-agent. The dependency closure comes from upstream's
# uv.lock (exported with hashes, wheels only, no resolver); only the core
# dependencies install, optional extras are left to the user.
#
# TLS trust is the OS store: agent/ssl_verify.py injects truststore, which
# reads /etc/ssl/certs through OpenSSL, so ca-certificates is a runtime dep.
let version = "1.0.1" in

{
  name = "hermes-agent",
  build_deps = [
    { file = "build.sh" } | Local,
    {
      url = "https://github.com/NousResearch/hermes-agent/archive/refs/tags/v%{version}.tar.gz",
      sha256 = "21364a22fea457c4ce3c52beb5e87933bdf19e7cb34e4f24f563b8b7b0ab92d1",
      extract = true,
      strip_prefix = "hermes-agent-%{version}",
    } | Source,
    base,
    toolchain,
    uv,
  ],

  needs =
    {
      dns = {},
      internet = {},
    } | Needs,

  runtime_deps = [
    python,
    ca-certificates,
  ],

  cmd = "./build.sh",
  build_args = {
    include version,
  },

  outputs = {
    bins = { glob = "usr/bin/hermes" } | OutputBin,
    # allow_executable: the locked dependencies include compiled extensions.
    libexec = { glob = "usr/libexec/hermes-agent/**", allow_executable = true } | OutputData,
  },

  attrs =
    {
      upstream_version = version,
      license_spdx = "MIT",
      source_provenance = {
        category = 'GithubRepo,
        owner = "NousResearch",
        repo = "hermes-agent",
      },
    } | Attrs,

  tests = {
    version =
      {
        class = 'Standalone,
        test_deps = [bash-bootstrap],
        cmds = [["/bin/bash", "-c", "hermes --version"]],
      } | Test,
  },
} | BuildSpec
