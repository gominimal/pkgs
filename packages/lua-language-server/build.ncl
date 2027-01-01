let { standaloneTest, Attrs, BuildSpec, Local, OutputBin, OutputLib, Source, Test, .. } = import "minimal.ncl" in

let { target, .. } = import "config.ncl" in

let base = import "../base/build.ncl" in
let base-build = import "../base-build/build.ncl" in
let glibc = import "../glibc/build.ncl" in
let tar = import "../tar/build.ncl" in

let version = "3.19.4" in
{
  name = "lua-language-server",
  # LuaLS (sumneko) language server, repackaged from the official
  # prebuilt Linux release tarballs.
  build_deps = [
    { file = "build.sh" } | Local,
    match {
      { arch = 'Amd64, .. } =>
        {
          url = "https://github.com/LuaLS/lua-language-server/releases/download/%{version}/lua-language-server-%{version}-linux-x64.tar.gz",
          sha256 = "a43117ea088ff99c5b312e57c2d491d5fe4d31c9014550778d95aee1e356a558",
        } | Source,
      { arch = 'Arm64, .. } =>
        {
          url = "https://github.com/LuaLS/lua-language-server/releases/download/%{version}/lua-language-server-%{version}-linux-arm64.tar.gz",
          sha256 = "daf2d6378fb77f33276918503e2bef365c68f5b53961e0a6a66ae22657340e6d",
        } | Source,
    } target,
    base-build,
    tar,
  ],

  runtime_deps = [
    base,
    glibc,
  ],

  cmd = "./build.sh",
  build_args = {
    include version,
  },

  outputs = {
    lua-language-server = { glob = "usr/bin/lua-language-server" } | OutputBin,
    install = { glob = "usr/share/lua-language-server/**", allow_data = true } | OutputLib,
  },

  tests = {
    version = standaloneTest "lua-language-server --version",
  },

  attrs =
    {
      upstream_version = version,
      license_spdx = "MIT",
      binary_from = "https://github.com/LuaLS/lua-language-server/releases",
    } | Attrs,
} | BuildSpec
