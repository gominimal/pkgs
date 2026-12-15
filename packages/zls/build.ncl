let { standaloneTest, upstream, Attrs, BuildSpec, Local, Needs, OutputBin, Source, Test, .. } = import "minimal.ncl" in

let base-build = import "../base-build/build.ncl" in
let zig = import "../zig/build.ncl" in

let version = "0.17.0" in
{
  name = "zls",
  # Zig language server, built from source with the zig package.
  # zls versions track zig minor versions; keep this in lockstep with
  # the upstream zig package (currently 0.17.0).
  #
  # Needs network: `zig build` fetches the dependencies declared in
  # build.zig.zon (known_folders, diffz, lsp_kit, ...), each verified
  # against the content hash pinned in that file.
  build_deps = [
    { file = "build.sh" } | Local,
    {
      url = "https://github.com/zigtools/zls/archive/refs/tags/%{version}.tar.gz",
      sha256 = "f77940720768daf67c01802ea3cf3029dfd8a74afd7b68b39676c4f814dd992e",
      extract = true,
      strip_prefix = "zls-%{version}",
    } | Source,
    base-build,
    zig,
  ],

  # No runtime deps: zls does not link libc, so the pinned-target build
  # in build.sh yields a fully static executable.
  runtime_deps = [],

  needs =
    {
      dns = {},
      internet = {},
    } | Needs,

  cmd = "./build.sh",

  outputs = {
    zls = { glob = "usr/bin/zls" } | OutputBin,
  },

  tests = {
    version = standaloneTest "zls --version",
  },

  attrs =
    {
      upstream_version = version,
      license_spdx = "MIT",
      source_provenance = {
        category = 'GithubRepo,
        owner = "zigtools",
        repo = "zls",
      },
    } | Attrs,
} | BuildSpec
