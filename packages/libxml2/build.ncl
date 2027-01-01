let { standaloneTest, Attrs, BuildSpec, Local, OutputBin, OutputData, OutputLib, Source, Test, .. } = import "minimal.ncl" in
let base-build = import "../base-build/build.ncl" in
let bash-bootstrap = import "../bash-bootstrap/build.ncl" in
let grep = import "../grep/build.ncl" in
let cmake = import "../cmake/build.ncl" in
let make = import "../make/build.ncl" in
let toolchain = import "../toolchain/build.ncl" in
let pkgconf = import "../pkgconf/build.ncl" in
let glibc = import "../glibc/build.ncl" in
let icu = import "../icu/build.ncl" in
let xz = import "../xz/build.ncl" in
let zlib = import "../zlib/build.ncl" in

let version = "2.15.4" in
{
  name = "libxml2",
  build_deps = [
    { file = "build.sh" } | Local,
    {
      url = "https://github.com/GNOME/libxml2/archive/refs/tags/v%{version}.tar.gz",
      sha256 = "bb01bd9ac9a7403f9706816fd6d3e7888041d32b0211075feb20e755d2a9f29d",
      extract = true,
      strip_prefix = "libxml2-%{version}",
    } | Source,
    base-build,
    cmake,
    make,
    toolchain,
    pkgconf,
    icu,
    xz,
    zlib,
  ],
  runtime_deps = [
    glibc,
    icu,
    xz,
    zlib,
  ],

  cmd = "./build.sh",

  outputs = {
    xmllint = { glob = "usr/bin/xmllint" } | OutputBin,
    xmlcatalog = { glob = "usr/bin/xmlcatalog" } | OutputBin,
    "xml2-config" = { glob = "usr/bin/xml2-config", allow_missing_interpreter = true } | OutputBin,

    libs = { glob = "usr/lib/libxml2.so*" } | OutputLib,
    includes = { glob = "usr/include/libxml2/**" } | OutputData,
    pkgconfig = { glob = "usr/lib/pkgconfig/libxml-2.0.pc" } | OutputData,
    cmake_data = { glob = "usr/lib/cmake/libxml2/**" } | OutputData,
  },

  attrs =
    {
      upstream_version = version,
      license_spdx = "MIT",
      repology_project = "libxml2",
      # Official GNOME GitHub mirror (canonical forge: gitlab.gnome.org); allowed by
      # AGENTS.md "Official upstream mirrors" for CPE/advisory coverage.
      source_provenance = {
        category = 'GithubRepo,
        owner = "GNOME",
        repo = "libxml2",
      },
    } | Attrs,

  tests = {
    smoketest = standaloneTest "/bin/xmllint --version",

    parse_xml =
      {
        class = 'Standalone,
        test_deps = [bash-bootstrap, grep],
        cmds = [
          ["/bin/bash", "-c", "echo '<root><item>hello</item></root>' > test.xml"],
          ["/bin/bash", "-c", "xmllint --xpath '/root/item/text()' test.xml | grep -q 'hello'"],
        ],
      } | Test,
  },
} | BuildSpec
