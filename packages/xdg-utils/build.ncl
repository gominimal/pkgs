let { Attrs, BuildSpec, Local, OutputBin, Source, Test, .. } = import "minimal.ncl" in
let base-build = import "../base-build/build.ncl" in
let bash-bootstrap = import "../bash-bootstrap/build.ncl" in
let sed = import "../sed/build.ncl" in
let findutils = import "../findutils/build.ncl" in
let gawk = import "../gawk/build.ncl" in
let grep = import "../grep/build.ncl" in
let coreutils = import "../coreutils/build.ncl" in
let bash = import "../bash/build.ncl" in
let make = import "../make/build.ncl" in
let patch = import "../patch/build.ncl" in
let toolchain = import "../toolchain/build.ncl" in

# xdg-utils — freedesktop.org desktop-integration scripts (xdg-open and
# friends). Pure POSIX shell, no compiled component.
#
# The agentbox image ships its OWN `container/xdg-open` wrapper over the top of
# this, because inside a container there is no desktop to hand a URL to. This
# package provides the rest of the suite (xdg-mime, xdg-settings, …) that the
# wrapper and various tools expect to exist.
#
# Upstream is GitLab (gitlab.freedesktop.org/xdg/xdg-utils), so `pkgmgr import`
# could not emit it and the source comes from the gs:// staging mirror.
let version = "1.2.1" in

{
  name = "xdg-utils",
  build_deps = [
    { file = "build.sh" } | Local,
    {
      url = "gs://minimal-staging-archives/xdg-utils-%{version}.tar.gz",
      sha256 = "f6b648c064464c2636884c05746e80428110a576f8daacf46ef2e554dcfdae75",
      extract = true,
      strip_prefix = "xdg-utils-v%{version}",
    } | Source,
    # Security backport: CVE-2020-27748. A mailto: link could attach a local
    # file to a new Thunderbird message. The first patch (upstream 5f3f563d69ae)
    # stops reading `attach=` from the link. The other two (239971678ece,
    # 700e5891fdbc) stop a quote in the recipients, subject or body from adding
    # the attachment field anyway. Upstream's three commits are in 1.3.0-rc.1.
    #
    # With 1.3.0, drop only the first patch unread. The rest holds changes of our
    # own, so compare each with 1.3.0 before dropping it: the to-cc-bcc patch keeps
    # `+` in addresses and sends the cut-off escape warning to stderr, and the
    # subject-body patch fixes upstream's `\'` in sed. The tests in build.sh fail
    # if one of these is lost.
    { file = "CVE-2020-27748.patch" } | Local,
    { file = "CVE-2020-27748-to-cc-bcc.patch" } | Local,
    { file = "CVE-2020-27748-subject-body.patch" } | Local,
    # Ours, not upstream: control bytes, which Thunderbird also takes for field
    # separators, are deleted. Recipient lists, UTF-8 addresses and --attach keep
    # working. Rebase it on 1.3.0 unless upstream has done the same.
    { file = "CVE-2020-27748-keep-recipients.patch" } | Local,
    base-build,
    make,
    patch,
    toolchain,
  ],

  runtime_deps = [
    bash,
    # These are SHELL SCRIPTS: they shell out to grep/cut/tr/awk/xargs/sed and
    # friends at run time. Nothing links them, so only an explicit runtime
    # declaration keeps them in the closure (CodeRabbit, #721).
    coreutils,
    grep,
    gawk,
    findutils,
    sed,
  ],

  cmd = "./build.sh",
  build_args = {
    include version,
  },

  outputs = {
    bins = { glob = "usr/bin/xdg-*" } | OutputBin,
  },

  attrs =
    {
      upstream_version = version,
      license_spdx = "MIT",
      repology_project = "xdg-utils",
    } | Attrs,

  tests = {
    smoketest =
      {
        class = 'Standalone,
        test_deps = [bash-bootstrap, grep],
        cmds = [
          # These are shell scripts, so the meaningful check is that they are
          # present, executable and parse — not that they can reach a desktop.
          ["/bin/bash", "-c", "/bin/xdg-open --version | grep -q xdg-open"],
          ["/bin/bash", "-c", "/bin/bash -n /bin/xdg-mime"],
        ],
      } | Test,
  },
} | BuildSpec
