let { standaloneTest, subsetOf, Attrs, BuildSpec, Local, Needs, OutputBin, OutputData, Test, .. } = import "minimal.ncl" in
let base = import "../base/build.ncl" in
let bash = import "../bash/build.ncl" in
let coreutils = import "../coreutils/build.ncl" in
let node-lts = import "../node-lts/build.ncl" in

# cf is Cloudflare's CLI. It is installed from npm with a committed lockfile,
# like wrangler: cf and every dependency are pinned by version and sha512.
let version = "1.4.0" in
{
  name = "cf",
  build_deps = [
    { file = "build.sh" } | Local,
    { file = "package.json" } | Local,
    { file = "package-lock.json" } | Local,
    base,
    node-lts,
  ],
  runtime_deps = [
    bash,
    coreutils,
    subsetOf node-lts ["node"],
  ],
  needs =
    {
      dns = {},
      internet = {},
    } | Needs,

  cmd = "./build.sh",
  build_args = {
    include version,
  },

  outputs = {
    cf = { glob = "usr/bin/cf" } | OutputBin,
    cloudflare = { glob = "usr/bin/cloudflare" } | OutputBin,
    libexec = { glob = "usr/libexec/cf/**", allow_executable = true } | OutputData,
  },

  attrs =
    {
      upstream_version = version,
      license_spdx = "MIT OR Apache-2.0",
      source_provenance = {
        category = 'GithubRepo,
        owner = "cloudflare",
        repo = "cf",
      },
    } | Attrs,

  tests = {
    version_check = standaloneTest "/bin/cf --version",
    # The three changes build.sh makes to upstream: the cloudflare name, no
    # update check, and usage telemetry off by default.
    minimal_defaults =
      {
        class = 'Standalone,
        test_deps = [],
        cmds = [
          ["/usr/bin/cloudflare", "--version"],
          [
            "/bin/bash",
            "-euc",
            m%"
              dist=/usr/libexec/cf/node_modules/cf/dist
              test -d "$dist"
              test ! -e "$dist/update-check-worker.mjs"
              [[ "$(</usr/bin/cf)" == *': "${CF_SEND_TELEMETRY:=false}"'* ]]
            "%,
          ],
        ],
      } | Test,
  },
} | BuildSpec
