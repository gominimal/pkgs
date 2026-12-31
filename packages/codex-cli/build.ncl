let { standaloneTest, subsetOf, Attrs, BuildSpec, Local, Needs, OutputBin, OutputData, Source, .. } = import "minimal.ncl" in
let { target, .. } = import "config.ncl" in
let base-build = import "../base-build/build.ncl" in
let rust = import "../rust/build.ncl" in
let toolchain = import "../toolchain/build.ncl" in
let pkgconf = import "../pkgconf/build.ncl" in
let cmake = import "../cmake/build.ncl" in
let libcap = import "../libcap/build.ncl" in
let detbuild = import "../detbuild/build.ncl" in

let gcc-runtime = import "../gcc-runtime/build.ncl" in
let glibc = import "../glibc/build.ncl" in
let openssl = import "../openssl/build.ncl" in
let git = import "../git/build.ncl" in
let sqlite = import "../sqlite/build.ncl" in
let zstd = import "../zstd/build.ncl" in
let oniguruma = import "../oniguruma/build.ncl" in
let bzip2 = import "../bzip2/build.ncl" in

let version = "0.180.0" in
# V8 for codex-code-mode-host (Code Mode's JavaScript runtime). Cargo's v8 is a git
# dependency on OpenAI's rusty_v8 fork with Chromium submodules, and its build script
# downloads a prebuilt V8. Instead, build.sh points the [patch] at this pinned source
# archive (the crate alone; the prebuilt path needs no submodules) and hands the build
# script the archive and bindings that upstream's own cargo release links. The sha256s
# are upstream's (MODULE.bazel, third_party/v8/rusty_v8_152_2_0.sha256). They move
# only when codex moves v8: build.sh fails if Cargo.lock's v8 or the fork rev change.
let v8_version = "152.2.0" in
let v8_rev = "90a65f887a0c0f048f3784afbcb320b373c8a2e0" in
let v8_release = "https://github.com/openai/codex/releases/download/rusty-v8-v%{v8_version}" in
let v8_prebuilt = fun triple archive_sha256 =>
  [
    {
      url = "%{v8_release}/librusty_v8_ptrcomp_sandbox_release_%{triple}.a.gz",
      sha256 = archive_sha256,
      extract = false,
    } | Source,
    {
      url = "%{v8_release}/src_binding_ptrcomp_sandbox_release_%{triple}.rs",
      sha256 = "3e4d5fecdbe0f98a6017e69d7ca82519a77fb032c5eb5e4cdbecdd3e2ec519d5",
      extract = false,
    } | Source,
  ]
in
{
  name = "codex-cli",
  build_deps =
    [
      { file = "build.sh" } | Local,
      {
        url = "https://github.com/openai/codex/archive/refs/tags/rust-v%{version}.tar.gz",
        sha256 = "fe7c2c5b7f594c902a23098c88529020372ad0f48227b2a01c16a15c7a6d115d",
        extract = true,
        strip_prefix = "codex-rust-v%{version}",
      } | Source,
      base-build,
      rust,
      toolchain,
      pkgconf,
      # aws-lc-sys (rustls -> tokio-tungstenite) builds aws-lc with cmake.
      cmake,
      openssl,
      # Linked instead of the -sys crates' vendored copies (see build.sh).
      sqlite,
      zstd,
      oniguruma,
      bzip2,
      # Deterministic getrandom/getentropy for the offline build (see build.sh).
      detbuild,
      {
        url = "https://github.com/openai-oss-forks/rusty_v8/archive/%{v8_rev}.tar.gz",
        sha256 = "b0b188d1f1d851abd78337818a28a15e84f143b082ce966976e9206617684373",
        extract = false,
      } | Source,
    ]
    @ match {
      { arch = 'Amd64, .. } => v8_prebuilt "x86_64-unknown-linux-gnu" "b3b490f2aa809eda7f6ac727f851fb00ce8355be72827577cfaac28c7137dbcd",
      { arch = 'Arm64, .. } => v8_prebuilt "aarch64-unknown-linux-gnu" "1054464a623006cdf5e25ae20877002bf3edb9a2c2f3e64f44a8714742b15e87",
    } target,

  runtime_deps = [
    glibc,
    subsetOf gcc-runtime ["libgcc"],
    openssl,
    libcap,
    git,
    subsetOf sqlite ["libs"],
    subsetOf zstd ["libzstd"],
    subsetOf oniguruma ["libs"],
    subsetOf bzip2 ["libs"],
  ],

  needs =
    {
      dns = {},
      internet = {},
    } | Needs,

  cmd = "./build.sh",
  build_args = {
    include version,
    include v8_version,
    include v8_rev,
  },

  outputs = {
    codex = { glob = "usr/bin/codex" } | OutputBin,
    # Code Mode's host process. codex looks for it next to its own executable; Code
    # Mode stays off until a user sets `[features] code_mode = true`.
    code_mode_host = { glob = "usr/bin/codex-code-mode-host" } | OutputBin,
    bash_completion = { glob = "usr/share/bash-completion/completions/codex" } | OutputData,
    zsh_completion = { glob = "usr/share/zsh/site-functions/_codex" } | OutputData,
    fish_completion = { glob = "usr/share/fish/vendor_completions.d/codex.fish" } | OutputData,
  },

  attrs =
    {
      upstream_version = version,
      license_spdx = "Apache-2.0",
      source_provenance = {
        category = 'GithubRepo,
        owner = "openai",
        repo = "codex",
      },
      # Cores it keeps busy (CPU / wall) on the build-bot: arm64 7701 s / 902 s = 8.5,
      # amd64 9173 s / 799 s = 11.5 (pkgs#1713).
      build_cost_multiple = 8,
      env_dir_mappings = [{ read_only = false, path = "~/.codex", class = 'State }],
    } | Attrs,

  tests = {
    smoketest = standaloneTest "/bin/codex --version",
    code_mode_host = standaloneTest "/bin/codex-code-mode-host --help",
  },
} | BuildSpec
