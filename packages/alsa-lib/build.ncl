let { Attrs, BuildSpec, Local, OutputBin, OutputData, OutputLib, Source, Test, .. } = import "minimal.ncl" in
let bash-bootstrap = import "../bash-bootstrap/build.ncl" in
let { target, .. } = import "config.ncl" in
let base-build = import "../base-build/build.ncl" in
let make = import "../make/build.ncl" in
let toolchain = import "../toolchain/build.ncl" in
let patch = import "../patch/build.ncl" in
let glibc = import "../glibc/build.ncl" in

let version = "1.2.16.1" in
{
  name = "alsa-lib",
  build_deps = [
    { file = "build.sh" } | Local,
    {
      # http://www.alsa-project.org/files/pub/lib/alsa-lib-1.2.16.1.tar.bz2
      url = "gs://minimal-staging-archives/alsa-lib-%{version}.tar.bz2",
      sha256 = "f740db7f488255944ffd4428416ee3390a96742856916433df468c281436480e",
      extract = true,
      strip_prefix = "alsa-lib-%{version}",
    } | Source,
    # Security backport: CVE-2026-90781, one-byte stack overrun of the 64-byte
    # `buf` in __snd_ctl_ascii_elem_id_parse (src/control/ctlparse.c) when an
    # element-id string carries a name of 64+ characters. Upstream fixed it in
    # alsa-project/alsa-lib commit f84cd4ced7b3 (2026-08-30), after 1.2.16.1, the
    # latest release; Debian carries the same commit as 1.2.16.1-2. Verbatim
    # `git format-patch` of that commit, applied fail-closed in build.sh.
    { file = "CVE-2026-90781.patch" } | Local,
    # f84cd4ce "follows" upstream 1e27d63ef6d1 (2026-06-02), which fixes the
    # same one-byte overrun on the numid= branch of the same function and is
    # also not in 1.2.16.1. f84cd4ce alone leaves that site open, so both are
    # carried. Verbatim `git format-patch` of 1e27d63e.
    #
    # VEX: the pkgsec vulnerability database holds a not_affected statement for
    # CVE-2026-90781 (products pkg:github/alsa-project/alsa-lib and
    # cpe:2.3:a:alsa-project:alsa-lib, justification
    # inline_mitigations_already_exist) that rests on both patches; see it with
    # `pkgmgr vex list --advisory=CVE-2026-90781` (gominimal/pkgmgr-rs). VEX
    # statements are version-blind: if either patch is dropped before an
    # upstream release contains the fix, withdraw that statement in the same
    # change.
    { file = "CVE-2026-90781-numid.patch" } | Local,
    # Security backport: CVE-2026-96674. The topology decoder adds two 32-bit
    # sizes from the file, so a crafted file wraps the sum past the bounds check
    # and the decoder reads beyond the buffer. Upstream commit f8253a68baf9.
    { file = "CVE-2026-96674.patch" } | Local,
    # Security backport: CVE-2026-96675. The multi PCM plugin indexes an array
    # with -1 for a channel the config leaves unbound, then aborts. Upstream
    # commit 81c4a89eb445, plus the two that follow it: it also refused valid
    # configs with unbound channels, which edffc5f7d5ac accepts again and
    # 36c34b261b80 makes safe in the channel-map handlers.
    # All four are verbatim upstream patches, not in 1.2.16.1; drop them with
    # the first release that contains them.
    { file = "CVE-2026-96675.patch" } | Local,
    { file = "CVE-2026-96675-sparse.patch" } | Local,
    { file = "CVE-2026-96675-chmap.patch" } | Local,
    base-build,
    make,
    patch,
    toolchain,
  ],
  runtime_deps = [
    glibc,
  ],

  cmd = "./build.sh",
  outputs = {
    aserver = { glob = "usr/bin/aserver" } | OutputBin,

    libasound = { glob = "usr/lib/libasound*.so*" } | OutputLib,
    libatopology = { glob = "usr/lib/libatopology*.so*" } | OutputLib,

    alsa_data = { glob = "usr/share/alsa/**" } | OutputData,

    ltconfigs = { glob = "usr/lib/*.la" } | OutputData,
    pkgconfigs = { glob = "usr/lib/pkgconfig/**" } | OutputData,
    aclocals = { glob = "usr/share/aclocal/*" } | OutputData,
    includes = { glob = "usr/include/**" } | OutputData,
  },

  attrs =
    {
      upstream_version = version,
      license_spdx = "LGPL-2.1-only",
      repology_project = "alsa-lib",
      source_provenance = {
        category = 'GithubRepo,
        owner = "alsa-project",
        repo = "alsa-lib",
      },
    } | Attrs,

  tests = {
    smoketest =
      {
        class = 'Standalone,
        test_deps = [bash-bootstrap],
        cmds = [["/usr/bin/bash", "-c", "/usr/bin/aserver -h; rc=$?; [ $rc -lt 126 ]"]],
      } | Test,
  },
} | BuildSpec
