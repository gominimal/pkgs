let { subsetOf, Attrs, BuildSpec, Local, OutputBin, Source, Test, .. } = import "minimal.ncl" in
let base-build = import "../base-build/build.ncl" in
let bash-bootstrap = import "../bash-bootstrap/build.ncl" in
let grep = import "../grep/build.ncl" in
let rust = import "../rust/build.ncl" in
let toolchain = import "../toolchain/build.ncl" in
let gcc-runtime = import "../gcc-runtime/build.ncl" in
let glibc = import "../glibc/build.ncl" in

# Vest's DSL compiler: turns a .vest description of a binary format into Rust
# parsers and serializers whose correctness Verus checks (with the vest_lib
# crate, which a project takes from crates.io at this same version).
let version = "0.2.4" in
let commit = "2c7a32e304d7b1bfd8a93fa0dd48367b3f3126bc" in
{
  name = "vest",
  build_deps = [
    { file = "build.sh" } | Local,
    # Tag vest-v0.2.4: `gh api repos/secure-foundations/vest/tarball/<commit>`, mirrored.
    {
      url = "gs://minimal-staging-archives/secure-foundations/vest/%{commit}.tar.gz",
      sha256 = "dd75ef96f7e5fff4a0fcc3c0f0a3c395a92a7a7e10daccf477c900b6e5468acc",
      extract = true,
      strip_prefix = "secure-foundations-vest-2c7a32e",
    } | Source,
    # `cargo vendor --locked --versioned-dirs` of the workspace (206 crates),
    # packed deterministically: sorted, mtime 0, root:root, gzip -n.
    {
      url = "gs://minimal-staging-archives/vest/vest-vendor-%{version}.tar.gz",
      sha256 = "ff12a07a4c1643e21e122a0626d8b6c0b82a6e8d6e6a460cc62681418db8a44c",
      extract = false,
    } | Source,
    base-build,
    rust,
    toolchain,
  ],

  runtime_deps = [
    glibc,
    subsetOf gcc-runtime ["libgcc"],
  ],

  cmd = "./build.sh",
  build_args = {
    include version,
  },

  outputs = {
    vest = { glob = "usr/bin/vest" } | OutputBin,
  },

  attrs =
    {
      upstream_version = version,
      license_spdx = "MIT",
      source_provenance = {
        category = 'GithubRepo,
        owner = "secure-foundations",
        repo = "vest",
      },
    } | Attrs,

  tests = {
    smoke =
      {
        class = 'Standalone,
        test_deps = [bash-bootstrap, grep],
        cmds = [
          ["/bin/bash", "-c", "vest --version | grep -q '%{version}'"],
          # A length-prefixed record compiles to Rust that names its format.
          ["/bin/bash", "-c", "printf 'msg = {\\n    @len: u16,\\n    data: [u8; @len],\\n}\\n' > /tmp/m.vest; vest /tmp/m.vest -o /tmp/m.rs && grep -q 'Msg' /tmp/m.rs"],
          # A reference to an undefined field is refused.
          ["/bin/bash", "-c", "printf 'msg = {\\n    data: [u8; @nope],\\n}\\n' > /tmp/b.vest; ! vest /tmp/b.vest -o /tmp/b.rs"],
        ],
      } | Test,
  },
} | BuildSpec
