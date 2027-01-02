let { standaloneTest, Attrs, BuildSpec, Local, OutputBin, OutputData, Source, Test, .. } = import "minimal.ncl" in
let { target, .. } = import "config.ncl" in
let base = import "../base/build.ncl" in
let bash-bootstrap = import "../bash-bootstrap/build.ncl" in
let coreutils = import "../coreutils/build.ncl" in
let glibc = import "../glibc/build.ncl" in
let grep = import "../grep/build.ncl" in
let llvm = import "../llvm/build.ncl" in
let toolchain = import "../toolchain/build.ncl" in

let version = "0.0.30" in
# Blood is written in Blood and no source for a non-Blood stage is public, so the
# first compiler has to be upstream's own binary. It is used only to build stage 1
# and is not shipped (build.sh). Each release names its seed in
# .github/release/seed.json; build.sh fails when these pins differ from that file,
# so they move together with `version`.
let seed_version = "0.0.29" in
let { amd64_sha256, arm64_sha256 } = {
  amd64_sha256 = "9b79537d6096747979ea1d63d92a14aacd4a041ab8e1b4c6e8e74329ab421083",
  arm64_sha256 = "7d89c373b932ae318c022644e7101fa9a2cd792ff293e76012c19abcc5b51025",
}
in
let seed_base = "https://github.com/anomalyco/blood/releases/download/v%{seed_version}" in
{
  name = "blood",
  build_deps = [
    { file = "build.sh" } | Local,
    {
      url = "https://github.com/anomalyco/blood/archive/refs/tags/v%{version}.tar.gz",
      sha256 = "29e0f3b40f6ef090eb334f1909a25c95c7194065a64277b2a367e8b742040b26",
      extract = true,
      strip_prefix = "blood-%{version}",
    } | Source,
    match {
      { arch = 'Amd64, .. } =>
        {
          url = "%{seed_base}/blood-%{seed_version}-linux-x86_64.tar.gz",
          sha256 = amd64_sha256,
        } | Source,
      { arch = 'Arm64, .. } =>
        {
          url = "%{seed_base}/blood-%{seed_version}-linux-arm64.tar.gz",
          sha256 = arm64_sha256,
        } | Source,
    } target,
    base,
    llvm,
    toolchain,
  ],
  # blood runs clang to compile and link what it builds. Linking also needs the C
  # startup files and libgcc, which the user's toolchain supplies, as for rust.
  runtime_deps = [
    glibc,
    llvm,
  ],

  cmd = "./build.sh",
  build_args = {
    include version,
    include seed_version,
  },

  outputs = {
    blood = { glob = "usr/bin/blood" } | OutputBin,
    libexec = { glob = "usr/libexec/blood/**", allow_executable = true } | OutputData,
    licenses = { glob = "usr/share/licenses/blood/*" } | OutputData,
  },

  attrs =
    {
      upstream_version = version,
      # MIT, plus the components THIRD-PARTY-NOTICES.md lists for the compiler and
      # standard library.
      license_spdx = "MIT AND Apache-2.0 AND BSD-3-Clause AND Unicode-3.0 AND SunPro",
      source_provenance = {
        category = 'GithubRepo,
        owner = "anomalyco",
        repo = "blood",
      },
      env_state_wiring = {
        env_var = "BLOOD_CACHE_DIR",
        prefix = "blood-cache",
      },
      build_cost_multiple = 3,
    } | Attrs,

  tests = {
    smoketest = standaloneTest "/usr/bin/blood --version",

    # No network: blood must use the standard library shipped beside it.
    new_test_build_run =
      {
        class = 'Standalone,
        test_deps = [bash-bootstrap, coreutils, grep, toolchain],
        cmds = [
          [
            "/bin/bash",
            "-c",
            m%"
              set -eu
              d=$(mktemp -d)
              export HOME="$d" BLOOD_CACHE_DIR="$d/cache" BLOOD_OFFLINE=1
              cd "$d"
              blood --version | grep -F "blood %{version}"
              blood new hello
              cd hello
              blood test
              blood build hello.main -o hello
              test "$(./hello)" = "hello from hello"
            "%
          ],
        ],
      } | Test,
  },
} | BuildSpec
