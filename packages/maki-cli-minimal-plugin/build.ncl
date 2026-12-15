let { Attrs, BuildSpec, Local, OutputData, Source, Test, .. } = import "minimal.ncl" in
let base = import "../base/build.ncl" in
let base-build = import "../base-build/build.ncl" in
let maki-cli = import "../maki-cli/build.ncl" in

# No release tag of minimal-skills holds the Maki files yet, so the pin is a
# commit.
let commit = "a7d1e9462dcb91338403ba7c0ab141cc3ab1c37b" in
{
  name = "maki-cli-minimal-plugin",

  build_deps = [
    { file = "build.sh" } | Local,
    {
      url = "https://github.com/gominimal/minimal-skills/archive/%{commit}.tar.gz",
      sha256 = "634c294db1b933cf5b9052061263200dda0cd0093280cb415b050c54604e55ea",
      extract = true,
      strip_prefix = "minimal-skills-%{commit}",
    } | Source,
    base-build,
  ],

  # The maki wrapper in maki-cli reads the primer this package installs. The
  # dependency points this way only: maki-cli does not depend on us.
  runtime_deps = [maki-cli],

  cmd = "./build.sh",

  outputs = {
    primer = { glob = "usr/share/maki/minimal/primer.md" } | OutputData,
  },

  attrs =
    {
      license_spdx = "MIT",
      source_provenance = {
        category = 'GithubRepo,
        owner = "gominimal",
        repo = "minimal-skills",
      },
    } | Attrs,

  tests = {
    layout_check =
      {
        class = 'Standalone,
        test_deps = [base],
        cmds = [
          # Maki loads no plugin, hook or skill from a path, so the primer is
          # the whole integration. The wrapper must exist and be executable, and
          # this package installs nothing else in its own directory.
          ["/bin/bash", "-c", "set -e; d=/usr/share/maki/minimal; test -s $d/primer.md; test ! -x $d/primer.md; test -x /usr/bin/maki; test \"$(find $d -type f | wc -l)\" = 1"],
        ],
      } | Test,
  },
} | BuildSpec
