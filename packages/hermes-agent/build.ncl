let { subsetOf, Attrs, BuildSpec, Local, Needs, OutputBin, OutputData, Source, Test, .. } = import "minimal.ncl" in
let base = import "../base/build.ncl" in
let bash-bootstrap = import "../bash-bootstrap/build.ncl" in
let grep = import "../grep/build.ncl" in
let ca-certificates = import "../ca-certificates/build.ncl" in
let python = import "../python/build.ncl" in
let sqlite = import "../sqlite/build.ncl" in
let toolchain = import "../toolchain/build.ncl" in
let uv = import "../uv/build.ncl" in

# Hermes Agent: installed from the tagged source tree into the private prefix
# usr/libexec/hermes-agent. The dependency closure comes from upstream's
# uv.lock (exported with hashes, wheels only, no resolver); only the core
# dependencies install, optional extras are left to the user.
#
# TLS trust is the OS store. agent/ssl_verify.py injects truststore, which reads
# /etc/ssl/certs through OpenSSL. Code that resolves certifi.where() directly
# (the per-provider ssl_ca_cert, the device-flow default) gets the system bundle
# too: build.sh patches certifi to return it, falling back to certifi's own
# cacert.pem only when the system bundle is absent. ca-certificates is therefore a
# runtime dep.
#
# Native extensions (pydantic-core, cryptography, jiter, pillow, pillow-heif,
# resvg-py, nemo-relay and others) are installed from the upstream manylinux
# wheels pinned by sha256 in uv.lock, some with bundled shared libraries. They are
# not built from source, because the lock pins wheels only and the build would
# need each project's own toolchain and vendored sources. The sha256 pins make the
# install reproducible.
let version = "1.0.1" in
# The commit the v1.0.1 tag points at, recorded in the install stamp.
let commit = "1432f26bd6df5474ce36fb3c77acf4555de283c7" in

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
    # hermes_cli.kanban_db imports sqlite3, which python links against libsqlite3.
    subsetOf sqlite ["libs"],
  ],

  cmd = "./build.sh",
  build_args = {
    include version,
    include commit,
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
        test_deps = [bash-bootstrap, grep],
        cmds = [
          ["/bin/bash", "-c", "hermes --version | grep -q 1.0.1"],
          # --version returns before the dependency imports; --help pulls in the
          # CLI and its dependencies, so a missing one fails here.
          ["/bin/bash", "-c", "hermes --help >/dev/null"],
          [
            "/bin/bash",
            "-c",
            "P=/usr/libexec/hermes-agent; PYTHONPATH=$P/src:$(echo $P/lib/python3.*/site-packages) python3 -c 'import hermes_cli.main, openai, pydantic, httpx, certifi; assert certifi.where() == \"/etc/ssl/certs/ca-certificates.crt\"'",
          ],
        ],
      } | Test,
  },
} | BuildSpec
