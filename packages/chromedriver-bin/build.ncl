let { subsetOf, Attrs, BuildSpec, Local, OutputBin, OutputData, Source, Test, .. } = import "minimal.ncl" in
let { target, .. } = import "config.ncl" in
let base-build = import "../base-build/build.ncl" in
let bash-bootstrap = import "../bash-bootstrap/build.ncl" in
let gawk = import "../gawk/build.ncl" in
let grep = import "../grep/build.ncl" in
let unzip = import "../unzip/build.ncl" in
let glibc = import "../glibc/build.ncl" in
let gcc-runtime = import "../gcc-runtime/build.ncl" in
let nss = import "../nss/build.ncl" in
let nspr = import "../nspr/build.ncl" in
let dbus = import "../dbus/build.ncl" in
let glib = import "../glib/build.ncl" in
let libxcb = import "../libxcb/build.ncl" in
let chromium-headless-shell-bin = import "../chromium-headless-shell-bin/build.ncl" in

# ChromeDriver from Chrome for Testing, at the SAME version as
# chromium-headless-shell-bin (ChromeDriver refuses a browser of a
# different major). Lets Selenium-driven browser tests (Rails system
# tests, Capybara + selenium-webdriver) run against packaged binaries
# instead of Selenium Manager downloading an unpinned Chrome + driver
# (~400 MB) at test time. Point Selenium at them with SE_OFFLINE=true and
# the browser/driver paths (see the test below).
#
# Prebuilt (binary_from below) because ChromeDriver is built inside the
# Chromium tree with gn and Chromium's own toolchain, which pkgs does not
# build from source yet; it ships on the same footing as
# chromium-headless-shell-bin.
#
# License: the CfT chromedriver zip carries LICENSE.chromedriver, the
# Chromium BSD-3-Clause grant, with no proprietary terms (unlike the full
# CfT `chrome` bundle, which ships Widevine). Re-checked at 157.0.8103.38 (both arches: LICENSE.chromedriver only, no Widevine, no proprietary terms).
#
# The version is NOT pinned here: it is chromium-headless-shell-bin's
# `upstream_version`, so the pair cannot drift. Bumping the browser changes
# the URLs below, so the two sha256s must be updated in the same change.
# A stale sha256 does NOT fail the fetch: sources are content-addressed, so
# the old zip is served from the store under its hash and the OLD driver
# gets built (pkgs#1003). The `matches_browser` test below is what catches
# it; pkgmgr's chromium updater re-pins both hashes with the browser.
let browser_version = chromium-headless-shell-bin.attrs.upstream_version in
{
  name = "chromedriver-bin",
  build_deps = [
    { file = "build.sh" } | Local,
    match {
      { arch = 'Amd64, .. } =>
        {
          url = "https://storage.googleapis.com/chrome-for-testing-public/%{browser_version}/linux64/chromedriver-linux64.zip",
          sha256 = "98c73c3882ea75f7783d6e746ce5e9d03e81132a28c40394e68a52859acd9fa2",
        } | Source,
      { arch = 'Arm64, .. } =>
        {
          url = "https://storage.googleapis.com/chrome-for-testing-public/%{browser_version}/linux-arm64/chromedriver-linux-arm64.zip",
          sha256 = "2e8fe68aceaf8dbcb2333ea7340f94e7c1804cbab17cb425b14da5dba5ddf8af",
        } | Source,
    } target,
    base-build,
    unzip,
  ],
  # DT_NEEDED of the 157.0.8103.78 binaries (re-read from both zips): libc/libdl/libpthread/libm,
  # libgcc_s, glib, nspr, nss and libxcb on both arches, plus libdbus-1 on amd64 only.
  # The amd64 binary needed libdbus-1 through 156, dropped it in 157.0.8103.38 and needs
  # it again in .78 (smoketest: "libdbus-1.so.3: cannot open shared object file"), so
  # re-read DT_NEEDED on every bump.
  runtime_deps =
    [
      glibc,
      subsetOf gcc-runtime ["libgcc"],
      nss,
      nspr,
      glib,
      libxcb,
    ]
    @ match {
      { arch = 'Amd64, .. } => [dbus],
      { arch = 'Arm64, .. } => [],
    } target,
  cmd = "./build.sh",
  outputs = {
    chromedriver = { glob = "usr/bin/chromedriver" } | OutputBin,
    licenses = { glob = "usr/share/licenses/chromedriver/**" } | OutputData,
  },
  attrs =
    {
      upstream_version = browser_version,
      license_spdx = "BSD-3-Clause",
      source_provenance = {
        category = 'GithubRepo,
        owner = "GoogleChromeLabs",
        repo = "chrome-for-testing",
      },
      binary_from =
        match {
          { arch = 'Amd64, .. } => "https://storage.googleapis.com/chrome-for-testing-public/%{browser_version}/linux64/chromedriver-linux64.zip",
          { arch = 'Arm64, .. } => "https://storage.googleapis.com/chrome-for-testing-public/%{browser_version}/linux-arm64/chromedriver-linux-arm64.zip",
        } target,
    } | Attrs,
  tests = {
    # Explicit argv + base: the string form of standaloneTest runs under a
    # shell, and this package (unlike headless-shell's wrapper) ships none.
    smoketest =
      {
        class = 'Standalone,
        test_deps = [],
        cmds = [["/bin/chromedriver", "--version"]],
      } | Test,
    # The driver must report the same version as the packaged browser.
    matches_browser =
      {
        class = 'Standalone,
        test_deps = [bash-bootstrap, chromium-headless-shell-bin, gawk, grep],
        cmds = [
          ["/bin/bash", "-c", "d=$(/bin/chromedriver --version | awk '{print $2}'); b=$(/bin/chromium-headless-shell --version | grep -oE '[0-9]+\\.[0-9]+\\.[0-9]+\\.[0-9]+'); test \"$d\" = \"$b\" && test \"$d\" = %{browser_version}"],
        ],
      } | Test,
  },
} | BuildSpec
