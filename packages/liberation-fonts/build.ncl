let { BuildSpec, Local, OutputData, Source, Test, .. } = import "minimal.ncl" in
let fontconfig = import "../fontconfig/build.ncl" in
let bash-bootstrap = import "../bash-bootstrap/build.ncl" in
let base-build = import "../base-build/build.ncl" in

let version = "2.1.5" in
{
  name = "liberation-fonts",
  build_deps = [
    { file = "build.sh" } | Local,
    {
      url = "https://github.com/liberationfonts/liberation-fonts/files/7261482/liberation-fonts-ttf-%{version}.tar.gz",
      sha256 = "7191c669bf38899f73a2094ed00f7b800553364f90e2637010a69c0e268f25d0",
      extract = true,
      strip_prefix = "liberation-fonts-ttf-%{version}",
    } | Source,
    base-build,
  ],

  cmd = "./build.sh",

  outputs = {
    fonts = { glob = "usr/share/fonts/liberation/**" } | OutputData,
  },

  attrs = {
    upstream_version = version,
    license_spdx = "OFL-1.1",
    source_provenance = {
      category = 'GithubRepo,
      owner = "liberationfonts",
      repo = "liberation-fonts",
    },
  },

  tests = {
    smoketest =
      {
        class = 'Standalone,
        test_deps = [bash-bootstrap, fontconfig],
        cmds = [
          [
            "/usr/bin/bash",
            "-c",
            m%%"
              set -e
              f=/usr/share/fonts/liberation/LiberationSans-Regular.ttf; test -s "$f"
              fam=$(/usr/bin/fc-query -f '%{family}' "$f") && [ "${fam%%,*}" = 'Liberation Sans' ]
            "%%
          ],
        ],
      } | Test,
  },
} | BuildSpec
