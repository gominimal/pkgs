let { standaloneTest, subsetOf, Attrs, BuildSpec, Local, Needs, OutputBin, OutputData, Source, Test, .. } = import "minimal.ncl" in
let base-build = import "../base-build/build.ncl" in
let bash = import "../bash/build.ncl" in
let bash-bootstrap = import "../bash-bootstrap/build.ncl" in
let ca-certificates = import "../ca-certificates/build.ncl" in
let coreutils = import "../coreutils/build.ncl" in
let node-lts = import "../node-lts/build.ncl" in
let pnpm = import "../pnpm/build.ncl" in
let ripgrep = import "../ripgrep/build.ncl" in

# Qwen Code is built from the tagged source with the pnpm lockfile it ships and
# esbuild-bundled into usr/libexec/qwen-code. Upstream vendors prebuilt native
# helpers under packages/core/vendor; none of them ship:
#   ripgrep       (rg for linux, darwin and win32): replaced by the ripgrep
#                 package. The CLI prefers an `rg` on PATH over its bundled one.
#   session-scan  (Rust helper for session search, usage and export scans),
#   landlock-run  (C helper for the Landlock sandbox): both are dropped; the
#                 CLI treats a missing helper as unavailable and uses its
#                 TypeScript scanners and the other sandbox backends.
#   tree-sitter   (wasm): the copy under dist/vendor is unused. The bundle
#                 embeds tree-sitter.wasm and tree-sitter-bash.wasm from the
#                 npm packages and loads them to parse shell commands.
# The assets step also copies prebuilt libopentui.so and tree-sitter wasm from
# npm into dist/opentui-assets; that tree is dropped too, and the OpenTUI
# renderer needs Bun, so the CLI uses its ink renderer under node.
# The web-shell UI bundle keeps two image-decoder wasm files (jbig2, openjpeg)
# that the pdfjs npm dependency carries. Those two and the two embedded
# tree-sitter modules are the wasm shipped, all prebuilt by their npm packages.
# The npm optional native addons (node-pty, clipboard, sharp, audio capture)
# are externals of the bundle and are not installed.
#
# etc/qwen-code/system-defaults.json is the file the CLI reads by default on
# Linux. It is the lowest-precedence settings scope, so a user's own
# ~/.qwen/settings.json can set either key back to true. It turns off
# general.enableAutoUpdate (the update check and the install, which cannot
# rewrite this install) and privacy.usageStatisticsEnabled.
#
# node-lts defaults to the system trust store (/etc/ssl/certs), and the CLI
# embeds no roots of its own, so ca-certificates is declared because the CLI
# verifies TLS against that store.
let version = "0.30.0" in
{
  name = "qwen-code",
  build_deps = [
    { file = "build.sh" } | Local,
    { file = "system-defaults.json" } | Local,
    {
      url = "https://github.com/QwenLM/qwen-code/archive/refs/tags/v%{version}.tar.gz",
      sha256 = "f4b9492f972e16052b8475d076916305f397d19c495d53454b6ce2d04097d9c5",
      extract = true,
      strip_prefix = "qwen-code-%{version}",
    } | Source,
    base-build,
    node-lts,
    pnpm,
  ],
  # bash for the shell tool, coreutils for the `#!/usr/bin/env node` shebang.
  runtime_deps = [
    bash,
    ca-certificates,
    coreutils,
    ripgrep,
    subsetOf node-lts ["node"],
  ],
  needs =
    {
      dns = {},
      internet = {},
    } | Needs,
  cmd = "./build.sh",
  build_args = { include version },
  outputs = {
    qwen = { glob = "usr/bin/qwen" } | OutputBin,
    libexec = { glob = "usr/libexec/qwen-code/**", allow_executable = true } | OutputData,
    defaults = { glob = "etc/qwen-code/system-defaults.json" } | OutputData,
    licenses = { glob = "usr/share/licenses/qwen-code/**" } | OutputData,
  },
  attrs =
    {
      upstream_version = version,
      license_spdx = "Apache-2.0",
      source_provenance = {
        category = 'GithubRepo,
        owner = "QwenLM",
        repo = "qwen-code",
      },
    } | Attrs,

  tests = {
    version_check =
      {
        class = 'Standalone,
        test_deps = [bash-bootstrap, coreutils],
        cmds = [
          ["/bin/bash", "-c", "test \"$(/bin/qwen --version)\" = '%{version}'"],
        ],
      } | Test,
    system_defaults =
      {
        class = 'Standalone,
        test_deps = [bash-bootstrap, coreutils],
        cmds = [
          ["/bin/bash", "-c", "node -e \"const s = JSON.parse(require('fs').readFileSync('/etc/qwen-code/system-defaults.json', 'utf8')); if (s.general.enableAutoUpdate !== false || s.privacy.usageStatisticsEnabled !== false) process.exit(1)\""],
          ["/bin/bash", "-c", "test \"$(/bin/qwen --version)\" = '%{version}'"],
        ],
      } | Test,
    help = standaloneTest "/bin/qwen --help",
  },
} | BuildSpec
