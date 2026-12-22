let { standaloneTest, Attrs, BuildSpec, Local, Needs, OutputBin, OutputData, OutputLib, Source, Test, .. } = import "minimal.ncl" in
let base = import "../base/build.ncl" in
let base-build = import "../base-build/build.ncl" in
let bash = import "../bash/build.ncl" in
let bun = import "../bun/build.ncl" in
let ca-certificates = import "../ca-certificates/build.ncl" in
let git = import "../git/build.ncl" in
let glibc = import "../glibc/build.ncl" in
let grep = import "../grep/build.ncl" in
let ripgrep = import "../ripgrep/build.ncl" in

# The CLI is released from the cline/cline monorepo under `cli-v*` tags. It is
# compiled with `bun build --compile`, so the binary embeds the packaged bun
# runtime, which trusts the system CA store by default.
#
# The binary also embeds a prebuilt libopentui.so (Zig, from the npm package
# @opentui/core-linux-<arch>) for the terminal UI. It is not rebuilt from
# source: OpenTUI 0.4.3 (anomalyco/opentui) requires zig 0.15.2 and its build
# gate and uucode dependency reject the packaged zig 0.17. The npm lockfile
# pins its version and integrity hash.
# Tracking issue for the source build:
# https://github.com/gominimal/pkgs/issues/2052
let version = "3.0.77" in
{
  name = "cline-cli",
  build_deps = [
    { file = "build.sh" } | Local,
    {
      url = "https://github.com/cline/cline/archive/refs/tags/cli-v%{version}.tar.gz",
      sha256 = "f5c84e542e6113a66aff5ece3705da0c69f2200602b8e85dc4a3250712999cfd",
      extract = true,
      strip_prefix = "cline-cli-v%{version}",
    } | Source,
    base-build,
    bun,
  ],

  # base: the agent runs shell commands through /bin/bash. bash: interpreter of
  # the /usr/bin/cline wrapper. git: checkpoints and the workspace manifest.
  # ripgrep: file search and indexing.
  runtime_deps = [
    base,
    bash,
    ca-certificates,
    git,
    glibc,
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
  },

  outputs = {
    cline = { glob = "usr/bin/cline" } | OutputBin,
    install = { glob = "usr/libexec/cline/cline" } | OutputLib,
    licenses = { glob = "usr/share/licenses/cline-cli/**" } | OutputData,
  },

  attrs =
    {
      upstream_version = version,
      # Cline's own code is Apache-2.0. The binary also bundles every module
      # its bundler reaches; upstream's build lists them, with their licence
      # texts, in THIRD_PARTY_NOTICES.txt (installed below). For 3.0.76 the
      # bundled npm packages are MIT, Apache-2.0, ISC, BSD-3-Clause,
      # BSD-2-Clause, 0BSD, Unlicense (robust-predicates), OFL-1.1 (fontsource
      # fonts), MPL-2.0 OR Apache-2.0 (dompurify) and BSD-3-Clause OR GPL-2.0
      # (node-forge), plus three under terms that forbid redistribution:
      #   @anthropic-ai/claude-agent-sdk 0.3.232 (via ai-sdk-provider-claude-code),
      #     LICENSE.md: "(c) Anthropic PBC. All rights reserved. Use is subject
      #     to the Legal Agreements outlined here". No redistribution grant.
      #   @sap/xsenv 6.2.2 and @sap/xssec 4.15.0 (via the SAP AI provider),
      #     SAP Developer License Agreement 3.1 and 3.2, section 2: "You may not
      #     ... b) provide or make the APIs, Tools or Software available to any
      #     third party".
      # url-template 2.0.8 (via googleapis-common) declares "BSD"; its LICENSE
      # is the BSD-3-Clause text. The embedded Bun runtime's components are
      # left to the bun package's own license_spdx.
      license_spdx = "Apache-2.0 AND LicenseRef-Anthropic-Proprietary AND LicenseRef-SAP-Developer-License AND MIT AND ISC AND BSD-3-Clause AND BSD-2-Clause AND 0BSD AND Unlicense AND OFL-1.1 AND (MPL-2.0 OR Apache-2.0) AND (BSD-3-Clause OR GPL-2.0-only)",
      redistributable = false,
      source_provenance = {
        category = 'GithubRepo,
        owner = "cline",
        repo = "cline",
      },
    } | Attrs,

  tests = {
    smoketest = standaloneTest "/usr/bin/cline --version",
    notices =
      {
        class = 'Standalone,
        test_deps = [bash, grep],
        cmds = [
          [
            "/bin/bash",
            "-c",
            "set -e; grep -q '^url-template 2.0.8$' /usr/share/licenses/cline-cli/THIRD_PARTY_NOTICES.txt; grep -q 'Bram Stein' /usr/share/licenses/cline-cli/THIRD_PARTY_NOTICES.txt; grep -q 'Apache License' /usr/share/licenses/cline-cli/LICENSE",
          ],
        ],
      } | Test,
    wrapper_defaults =
      {
        class = 'Standalone,
        test_deps = [bash, grep],
        cmds = [
          [
            "/bin/bash",
            "-c",
            "set -e; grep -q 'CLINE_TELEMETRY_DISABLED:=1' /usr/bin/cline; grep -q 'CLINE_NO_AUTO_UPDATE:=1' /usr/bin/cline; /usr/bin/cline --version",
          ],
        ],
      } | Test,
  },
} | BuildSpec
