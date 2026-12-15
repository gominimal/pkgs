let { standaloneTest, Attrs, BuildSpec, Local, Needs, OutputBin, OutputData, Source, Test, .. } = import "minimal.ncl" in
let base-build = import "../base-build/build.ncl" in
let bash = import "../bash/build.ncl" in
let bash-bootstrap = import "../bash-bootstrap/build.ncl" in
let bun = import "../bun/build.ncl" in
let git = import "../git/build.ncl" in
let glibc = import "../glibc/build.ncl" in
let grep = import "../grep/build.ncl" in
let ripgrep = import "../ripgrep/build.ncl" in

let version = "7.8.40" in
# models.dev commit whose catalog is embedded in the binary at build time.
let models_dev_rev = "5671206159abb8ce8b6765674a23c4ad0bb72674" in
{
  name = "kilocode-cli",
  build_deps = [
    { file = "build.sh" } | Local,
    {
      url = "https://github.com/Kilo-Org/kilocode/archive/refs/tags/v%{version}.tar.gz",
      sha256 = "dea1103ebbb9b015a22b1bb8fcb6ccd07fc51f7d06f9b4973f4590bba3795656",
    } | Source,
    {
      url = "https://github.com/anomalyco/models.dev/archive/%{models_dev_rev}.tar.gz",
      sha256 = "0f68db87a690c9a85bd747666d7cfca120eaee20acb66acda130bef40ee21b4b",
    } | Source,
    base-build,
    bun,
  ],

  # The compiled binary runs with --use-system-ca and reads /etc/ssl/certs. The
  # store arrives through the needs.internet injection and git, which depends
  # on curl, so it is not declared here.
  # usr/bin/kilo is a bash wrapper that turns auto-update and telemetry off.
  runtime_deps = [
    bash,
    glibc,
    git,
    ripgrep,
  ],

  needs =
    {
      dns = {},
      internet = {},
    } | Needs,

  cmd = "./build.sh",
  build_args = {
    include version,
    include models_dev_rev,
  },

  outputs = {
    kilo = { glob = "usr/bin/kilo" } | OutputBin,
    libexec = { glob = "usr/libexec/kilocode-cli/**", allow_executable = true } | OutputData,
  },

  attrs =
    {
      upstream_version = version,
      license_spdx = "MIT",
      build_cost_multiple = 3,
      source_provenance = {
        category = 'GithubRepo,
        owner = "Kilo-Org",
        repo = "kilocode",
      },
      env_dir_mappings = [
        { read_only = false, path = "~/.local/share/kilo", class = 'State },
        { read_only = false, path = "~/.config/kilo", class = 'State },
      ],
    } | Attrs,

  tests = {
    smoketest = standaloneTest "/bin/kilo --version",
    # The wrapper defaults auto-update and telemetry off.
    defaults_off =
      {
        class = 'Standalone,
        test_deps = [bash-bootstrap, grep],
        cmds = [
          ["/bin/bash", "-c", "grep -qx ': \"${KILO_DISABLE_AUTOUPDATE:=1}\"' /usr/bin/kilo && grep -qx ': \"${KILO_TELEMETRY_LEVEL:=off}\"' /usr/bin/kilo && /usr/bin/kilo --version"],
        ],
      } | Test,
  },
} | BuildSpec
