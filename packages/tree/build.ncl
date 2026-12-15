let { Attrs, BuildSpec, Local, OutputBin, Source, Test, .. } = import "minimal.ncl" in
let base-build = import "../base-build/build.ncl" in
let bash-bootstrap = import "../bash-bootstrap/build.ncl" in
let coreutils = import "../coreutils/build.ncl" in
let grep = import "../grep/build.ncl" in
let glibc = import "../glibc/build.ncl" in
let make = import "../make/build.ncl" in
let toolchain = import "../toolchain/build.ncl" in

# tree — recursive directory listing.
#
# Needed by the agentbox image. Upstream lives on GitLab
# (OldManProgrammer/unix-tree), not GitHub, which is why `pkgmgr import wolfi`
# could resolve the recipe but refused to emit: the renderer only handles
# github sources today. Hand-written for that reason.
#
# Sourced from the gs:// staging mirror like every other non-github package
# here — a direct gitlab.com URL is also not reachable from the build sandbox.
let version = "2.3.2" in

{
  name = "tree",
  build_deps = [
    { file = "build.sh" } | Local,
    {
      url = "gs://minimal-staging-archives/unix-tree-%{version}.tar.gz",
      sha256 = "513a53cbc42ca1f4ea06af2bab1f5283524a3848266b1d162416f8033afc4985",
      extract = true,
      strip_prefix = "unix-tree-%{version}",
    } | Source,
    base-build,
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
    bin = { glob = "usr/bin/tree" } | OutputBin,
  },

  attrs =
    {
      upstream_version = version,
      license_spdx = "GPL-2.0-or-later",
      repology_project = "tree",
      # Without this the package is DARK: no provenance means no vuln query
      # runs at all, so it reports 0/0/0 for an infrastructural reason rather
      # than because it is clean. The coverage gate flagged it as NEW dark on
      # 2026-09-22; it arrived in #721 without provenance.
      #
      # Upstream is `unix-tree` on gitlab.com (the source tarball is
      # unix-tree-%{version}.tar.gz), and tag 2.3.2 there matches what we ship.
      # Gitlab provenance carries `host` because GitLab is federated — the same
      # owner/repo on two instances are different projects. Same shape psmisc
      # uses.
      source_provenance = {
        category = 'Gitlab,
        host = "gitlab.com",
        owner = "OldManProgrammer",
        repo = "unix-tree",
      },
    } | Attrs,

  tests = {
    smoketest =
      {
        class = 'Standalone,
        test_deps = [bash-bootstrap, coreutils, grep],
        cmds = [
          # Assert it actually walks a tree, not just that it exits 0.
          ["/bin/bash", "-c", "mkdir -p /tmp/t/a/b && /bin/tree /tmp/t | grep -q b"],
          ["/bin/bash", "-c", "/bin/tree --version | grep -q %{version}"],
        ],
      } | Test,
  },
} | BuildSpec
