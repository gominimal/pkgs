let { subsetOf, Attrs, BuildSpec, Local, OutputBin, OutputData, OutputLib, Source, Test, .. } = import "minimal.ncl" in
let gcc-runtime = import "../gcc-runtime/build.ncl" in
let curl = import "../curl/build.ncl" in
let gettext = import "../gettext/build.ncl" in
let expat = import "../expat/build.ncl" in
let make = import "../make/build.ncl" in
let openssl = import "../openssl/build.ncl" in
let pcre2 = import "../pcre2/build.ncl" in
let python-bootstrap = import "../python-bootstrap/build.ncl" in
let base-build = import "../base-build/build.ncl" in
let bash-bootstrap = import "../bash-bootstrap/build.ncl" in
let coreutils = import "../coreutils/build.ncl" in
let grep = import "../grep/build.ncl" in
let rust = import "../rust/build.ncl" in
let toolchain = import "../toolchain/build.ncl" in
let zlib = import "../zlib/build.ncl" in

let version = "2.98.0" in
{
  name = "git",
  build_deps = [
    { file = "build.sh" } | Local,
    {
      # https://www.kernel.org/pub/software/scm/git/git-2.98.0.tar.xz
      url = "gs://minimal-staging-archives/git-%{version}.tar.xz",
      sha256 = "e47d8a27b093a7f1c3bb7dd0b11af9a9f187b14b62349033f45e7e3c7ad15725",
      extract = true,
      strip_prefix = "git-%{version}",
    } | Source,
    base-build,
    gettext,
    make,
    python-bootstrap,
    # git 2.55 builds a Rust component (libgitcore.a) via cargo; supplies the toolchain.
    rust,
    toolchain,
  ],
  runtime_deps = [
    # glibc dlopens libgcc_s.so.1 to unwind on pthread_exit and aborts without it.
    # A dlopen is not DT_NEEDED, so missing-runtime_deps can't see it.
    subsetOf gcc-runtime ["libgcc"],
    curl,
    expat,
    openssl,
    pcre2,
    zlib,
  ],

  cmd = "./build.sh",

  outputs = {
    git = { glob = "usr/bin/git" } | OutputBin,
    git-shell = { glob = "usr/bin/git-shell" } | OutputBin,
    git-upload-archive = { glob = "usr/bin/git-upload-archive" } | OutputBin,
    git-upload-pack = { glob = "usr/bin/git-upload-pack" } | OutputBin,
    git-receive-pack = { glob = "usr/bin/git-receive-pack" } | OutputBin,
    scalar = { glob = "usr/bin/scalar" } | OutputBin,
    bins = { glob = "usr/bin/*" } | OutputBin,

    git_core = { glob = "usr/libexec/git-core/*", allow_data = true } | OutputLib,
    git_core_mergetools = { glob = "usr/libexec/git-core/mergetools/*", allow_data = true } | OutputLib,

    locale = { glob = "usr/share/locale/**/*" } | OutputData,
  },
  attrs =
    {
      upstream_version = version,
      license_spdx = "GPL-2.0-only",
      repology_project = "git",
      source_provenance = {
        category = 'GithubRepo,
        owner = "git",
        repo = "git",
      },
    } | Attrs,

  tests = {
    version_check =
      {
        class = 'Standalone,
        test_deps = [],
        cmds = [
          ["git", "--version"],
        ],
      } | Test,
    basic_repo_ops =
      {
        class = 'Standalone,
        test_deps = [bash-bootstrap, coreutils, grep],
        cmds = [
          ["/bin/bash", "-c", "mkdir repo && cd repo && git init"],
          ["/bin/bash", "-c", "cd repo && echo 'hello' > file.txt && git add file.txt"],
          ["/bin/bash", "-c", "cd repo && git -c user.email=test@test.com -c user.name=Test commit -m 'initial commit'"],
          ["/bin/bash", "-c", "cd repo && git log --oneline | grep -q 'initial commit'"],
          ["/bin/bash", "-c", "cd repo && echo 'world' >> file.txt && git add file.txt"],
          ["/bin/bash", "-c", "cd repo && git -c user.email=test@test.com -c user.name=Test commit -m 'second commit'"],
          ["/bin/bash", "-c", "cd repo && git log --oneline | wc -l | grep -q '^2$'"],
          ["/bin/bash", "-c", "cd repo && git checkout -b newbranch"],
          ["/bin/bash", "-c", "cd repo && git branch | grep -q '\\* newbranch'"],
          ["/bin/bash", "-c", "cd repo && echo 'branch content' > branch.txt && git add branch.txt && git -c user.email=test@test.com -c user.name=Test commit -m 'branch commit'"],
          ["/bin/bash", "-c", "cd repo && git checkout master || git checkout main"],
          ["/bin/bash", "-c", "cd repo && ! test -f branch.txt"],
        ],
      } | Test,
  },
} | BuildSpec
