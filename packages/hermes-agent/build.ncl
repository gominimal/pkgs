let { subsetOf, Attrs, BuildSpec, Local, Needs, OutputBin, OutputData, Source, Test, .. } = import "minimal.ncl" in
let base-build = import "../base-build/build.ncl" in
let bash-bootstrap = import "../bash-bootstrap/build.ncl" in
let findutils = import "../findutils/build.ncl" in
let grep = import "../grep/build.ncl" in
let coreutils = import "../coreutils/build.ncl" in
let ca-certificates = import "../ca-certificates/build.ncl" in
let python = import "../python/build.ncl" in
let sqlite = import "../sqlite/build.ncl" in
let toolchain = import "../toolchain/build.ncl" in
let uv = import "../uv/build.ncl" in
let cython = import "../cython/build.ncl" in
let freetype = import "../freetype/build.ncl" in
let harfbuzz = import "../harfbuzz/build.ncl" in
let lcms2 = import "../lcms2/build.ncl" in
let libffi = import "../libffi/build.ncl" in
let libjpeg-turbo = import "../libjpeg-turbo/build.ncl" in
let libwebp = import "../libwebp/build.ncl" in
let libxcb = import "../libxcb/build.ncl" in
let maturin = import "../maturin/build.ncl" in
let openjpeg = import "../openjpeg/build.ncl" in
let openssl = import "../openssl/build.ncl" in
let pkgconf = import "../pkgconf/build.ncl" in
let rust = import "../rust/build.ncl" in
let setuptools = import "../setuptools/build.ncl" in
let zlib = import "../zlib/build.ncl" in

# Hermes Agent: installed from the tagged source tree into the private prefix
# usr/libexec/hermes-agent. The dependency closure comes from upstream's
# uv.lock (exported with hashes, wheels only, no resolver); only the core
# dependencies install, optional extras are left to the user.
#
# TLS trust is the OS store. agent/ssl_verify.py injects truststore, which reads
# /etc/ssl/certs through OpenSSL. Code that resolves certifi.where() directly
# (the per-provider ssl_ca_cert, the device-flow default) gets the system bundle
# too: build.sh patches certifi to return it and deletes certifi's own cacert.pem,
# so no bundle ships. ca-certificates is therefore a runtime dep.
#
# Every distribution with compiled code is built from its sdist (pip
# --no-build-isolation, hash-pinned by the lock): the Rust ones with maturin, Pillow
# against pkgs' codec libraries, cryptography against pkgs' OpenSSL. The remaining
# distributions are pure Python wheels. pillow-heif, resvg-py, nemo-relay and
# firecrawl-anydoc are left out: Hermes imports them lazily and runs without them
# (no HEIF/AVIF decode, no SVG icon rendering, no Relay runtime, no document
# extraction in read_file).
#
# The wrapper sets HERMES_DISABLE_LAZY_INSTALLS=1, so Hermes' package manager does
# not download prebuilt tools or extras into HERMES_HOME at run time.
let version = "1.1.2" in
# The commit the v1.1.2 tag points at, recorded in the install stamp.
let commit = "d8778557d325ba4ad5c7da02ec9717c7e7b72e66" in
# For tests: inside `tests`, `version` names the version test, not this string.
let pkg_version = version in

{
  name = "hermes-agent",
  build_deps = [
    { file = "build.sh" } | Local,
    {
      url = "https://github.com/NousResearch/hermes-agent/archive/refs/tags/v%{version}.tar.gz",
      sha256 = "286541abb2def8b508cc7b0e795efe30412b5e907cb4fb608f2a2d6c79ec908e",
      extract = true,
      strip_prefix = "hermes-agent-%{version}",
    } | Source,
    base-build,
    toolchain,
    uv,
    cython,
    maturin,
    pkgconf,
    rust,
    setuptools,
    # Pillow codecs and their headers.
    freetype,
    harfbuzz,
    lcms2,
    libffi,
    libjpeg-turbo,
    libwebp,
    libxcb,
    openjpeg,
    openssl,
    zlib,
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
    # Shared libraries the built extensions link.
    subsetOf freetype ["libs"],
    subsetOf lcms2 ["libs"],
    subsetOf libjpeg-turbo ["libs"],
    subsetOf libwebp ["libs"],
    subsetOf libxcb ["libs"],
    subsetOf openjpeg ["libs"],
    subsetOf openssl ["libssl", "libcrypto"],
  ],

  cmd = "./build.sh",
  build_args = {
    include version,
    include commit,
  },

  outputs = {
    bins = { glob = "usr/bin/hermes" } | OutputBin,
    # allow_executable: the dependencies include compiled extensions.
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
        test_deps = [bash-bootstrap, coreutils, findutils, grep],
        cmds = [
          ["/bin/bash", "-c", "hermes --version | grep -qF %{pkg_version}"],
          # --version returns before the dependency imports; --help pulls in the
          # CLI and its dependencies, so a missing one fails here.
          ["/bin/bash", "-c", "hermes --help >/dev/null"],
          # A directory holding its own hermes_cli must not shadow the installed one,
          # and the wrapper turns off the runtime package manager.
          [
            "/bin/bash",
            "-c",
            "d=$(mktemp -d); mkdir $d/hermes_cli; echo 'raise SystemExit(\"hijacked\")' > $d/hermes_cli/__init__.py; cd $d && hermes --version | grep -qF %{pkg_version} && grep -q HERMES_DISABLE_LAZY_INSTALLS=1 /usr/bin/hermes",
          ],
          # An empty or relative entry in the caller's PYTHONPATH must not put the
          # current directory on sys.path, where a sitecustomize.py would run.
          [
            "/bin/bash",
            "-c",
            "d=$(mktemp -d); echo 'raise SystemExit(\"hijacked\")' > $d/sitecustomize.py; cd $d && PYTHONPATH=/nonexistent: hermes --version | grep -qF %{pkg_version} && PYTHONPATH=.:rel hermes --version | grep -qF %{pkg_version}",
          ],
          [
            "/bin/bash",
            "-c",
            "P=/usr/libexec/hermes-agent; PYTHONPATH=$P/src:$(echo $P/lib/python3.*/site-packages) python3 -c 'import hermes_cli.main, openai, pydantic, httpx, certifi; assert certifi.where() == \"/etc/ssl/certs/ca-certificates.crt\"' && ! find $P -name cacert.pem | grep -q .",
          ],
          # The computer_use program tool starts quickjs-ng (built from its sdist)
          # in a worker process; available() runs one program through it.
          [
            "/bin/bash",
            "-c",
            "P=/usr/libexec/hermes-agent; PYTHONPATH=$P/src:$(echo $P/lib/python3.*/site-packages) python3 -c 'from tools.computer_use.program import available; assert available()'",
          ],
        ],
      } | Test,
  },
} | BuildSpec
