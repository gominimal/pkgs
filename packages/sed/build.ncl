let { standaloneTest, Attrs, BuildSpec, Local, OutputBin, OutputData, Source, Test, .. } = import "minimal.ncl" in
let { target, .. } = import "config.ncl" in
let acl = import "../acl/build.ncl" in
let attr = import "../attr/build.ncl" in
let bash-bootstrap = import "../bash-bootstrap/build.ncl" in
let binutils = import "../binutils/build.ncl" in
let coreutils = import "../coreutils/build.ncl" in
let findutils = import "../findutils/build.ncl" in
let gawk-bootstrap = import "../gawk-bootstrap/build.ncl" in
let gcc = import "../gcc/build.ncl" in
let glibc = import "../glibc/build.ncl" in
let grep = import "../grep/build.ncl" in
let linux_headers = import "../linux_headers/build.ncl" in
let make = import "../make/build.ncl" in
let sed = import "../sed/build.ncl" in
let tar = import "../tar/build.ncl" in

let version = "4.10" in
{
  name = "sed",
  build_deps = [
    { file = "build.sh" } | Local,
    {
      url = "gs://minimal-staging-archives/sed-%{version}.tar.xz",
      sha256 = "b8e72182b2ec96a3574e2998c47b7aaa64cc20ce000d8e9ac313cc07cecf28c7"
    } | Source,
    acl,
    bash-bootstrap,
    binutils,
    coreutils,
    findutils,
    gawk-bootstrap,
    gcc,
    glibc,
    grep,
    linux_headers,
    make,
    sed,
    tar,
  ],
  runtime_deps = [
    acl,
  ],

  cmd = "./build.sh",
  outputs = {
    sed = { glob = "usr/bin/sed" } | OutputBin,

    mans = { glob = "usr/share/man/**" } | OutputData,
    infos = { glob = "usr/share/info/*.info" } | OutputData,
    locales = { glob = "usr/share/locale/**" } | OutputData,
  },
  attrs =
    {
      upstream_version = version,
      license_spdx = "GPL-3.0-only",
      source_provenance = {
        category = 'GnuProject,
        name = "sed",
      },
    } | Attrs,

  replace_on_cycle =
    {
      name = "sed (prebuilt)",
      prebuilt = true,
      build_deps = [
        match {
          { arch = 'Amd64, .. } =>
            {
              # gominimal/bootstrap gen-13 object (generations/gen-13/manifest.json)
              url = "gs://minimal-bootstrap/gen-13/sha256/722f241a9258a2e3eb6548e89a614166e68669573b7b174dcb8dd06c3ca687a6/sed-x86_64.tar.zst",
              sha256 = "722f241a9258a2e3eb6548e89a614166e68669573b7b174dcb8dd06c3ca687a6",
              extract = true,
            } | Source,
          { arch = 'Arm64, .. } =>
            {
              # gominimal/bootstrap gen-13 object (generations/gen-13/manifest.json)
              url = "gs://minimal-bootstrap/gen-13/sha256/984821382f427113400f00376c185add2d1d6d4ec91665b4e83ab206f5b41e11/sed-aarch64.tar.zst",
              sha256 = "984821382f427113400f00376c185add2d1d6d4ec91665b4e83ab206f5b41e11",
              extract = true,
            } | Source,
        } target,
      ],
      # usr/bin/sed NEEDs libacl.so.1, libattr.so.1 and libc.so.6.
      runtime_deps = [
        acl,
        attr,
        glibc,
      ],
      outputs = {
        sed = { glob = "usr/bin/sed" } | OutputBin,
      },
    } | BuildSpec,

  tests = {
    smoketest = standaloneTest "/bin/sed --version",

    text =
      {
        class = 'Standalone,
        test_deps = [bash-bootstrap, coreutils, grep],
        cmds = [
          # verify substitution
          ["/bin/bash", "-c", "echo 'hello world' > input.txt"],
          ["/bin/bash", "-c", "sed 's/world/universe/' input.txt > output.txt"],
          ["/bin/bash", "-c", "grep -q 'hello universe' output.txt"],
          # verify in-place edit
          ["/bin/bash", "-c", "echo 'hello world' > input2.txt"],
          ["/bin/sed", "-i", "s/hello/hi/", "input2.txt"],
          ["/bin/bash", "-c", "grep -q '^hi world$' input2.txt"],
          # verify line extraction
          ["/bin/bash", "-c", "echo 'line1\nline2\nline3' > multi.txt"],
          ["/bin/bash", "-c", "sed -n '2p' multi.txt | grep -q '^line2$'"],
        ],
      } | Test,
  },
} | BuildSpec
