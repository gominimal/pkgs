let { subsetOf, Attrs, BuildSpec, Local, Needs, OutputBin, OutputData, Source, Test, .. } = import "minimal.ncl" in
let base = import "../base/build.ncl" in
let bash-bootstrap = import "../bash-bootstrap/build.ncl" in
let coreutils = import "../coreutils/build.ncl" in
let gcc-runtime = import "../gcc-runtime/build.ncl" in
let glibc = import "../glibc/build.ncl" in
let patch = import "../patch/build.ncl" in
let rust = import "../rust/build.ncl" in
let toolchain = import "../toolchain/build.ncl" in

# The date of the anthropics/rattle main commit this builds (3237c149), as for
# antt: upstream publishes no releases or tags.
let version = "20261217" in
let rattle_sha = "3237c1496bb7566637d2bacf51c67d8c984d4e56" in
{
  name = "rattle",
  # Rattle, a Rust dialect whose functions carry contracts proved in AnTT, and
  # whose backend is verified against the same theorem. The compiler is written
  # in Rattle and bootstraps from AnTT: rattle/bootstrap.sh builds AnTT, has it
  # build a first compiler, and rebuilds that four times, requiring the last two
  # builds to be equal byte for byte. Upstream calls it a research preview, not
  # maintained; it supports only x86-64 Linux, and its programs need AVX2.
  #
  # glibc.patch builds the bootstrap for glibc rather than musl, which our rust
  # has no target for. The bootstrap takes 4 to 6 hours on 12 cores and 32 GiB.
  # The standard library's source is installed under /usr/share/rattle/library.
  build_deps = [
    { file = "build.sh" } | Local,
    { file = "glibc.patch" } | Local,
    {
      url = "https://github.com/anthropics/rattle/archive/%{rattle_sha}.tar.gz",
      sha256 = "4e5d430bc3da0ac290af65d97899923e08cb2941e95258d198666c8b752446f0",
      extract = true,
      strip_prefix = "rattle-%{rattle_sha}",
    } | Source,
    base,
    patch,
    rust,
    toolchain,
  ],
  runtime_deps = [
    glibc,
    subsetOf gcc-runtime ["libgcc"],
  ],
  # cargo fetches the crates in antt/Cargo.lock; the compiler's image then
  # builds from them --offline.
  needs =
    {
      dns = {},
      internet = {},
    } | Needs,

  cmd = "./build.sh",
  build_args = {
    include version,
  },
  outputs = {
    rattle = { glob = "usr/bin/rattle" } | OutputBin,
    library = { glob = "usr/share/rattle/library/**" } | OutputData,
    licenses = { glob = "usr/share/doc/rattle/**" } | OutputData,
  },

  attrs =
    {
      upstream_version = version,
      # The compiler, its library and AnTT are Apache-2.0. The executable also
      # holds Rust's standard library and crates (MIT OR Apache-2.0), LLVM's
      # unwinder and builtins (Apache-2.0 WITH LLVM-exception), and the library
      # ports memchr (Unlicense OR MIT) and Unicode's tables (Unicode-3.0);
      # rattle/NOTICE and bootstrap/notices.md list each, installed under
      # /usr/share/doc/rattle.
      license_spdx = "Apache-2.0 AND MIT AND Apache-2.0 WITH LLVM-exception AND Unicode-3.0",
      source_provenance = {
        category = 'GithubRepo,
        owner = "anthropics",
        repo = "rattle",
      },
      build_cost_multiple = 12,
    } | Attrs,

  tests = {
    help =
      {
        class = 'Standalone,
        test_deps = [base, bash-bootstrap, coreutils],
        cmds = [["/bin/bash", "-c", "rattle --help"]],
      } | Test,
  },
} | BuildSpec
