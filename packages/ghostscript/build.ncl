let { standaloneTest, subsetOf, Attrs, BuildSpec, Local, OutputBin, OutputData, Source, .. } = import "minimal.ncl" in
let base-build = import "../base-build/build.ncl" in
let toolchain = import "../toolchain/build.ncl" in
let make = import "../make/build.ncl" in
let pkgconf = import "../pkgconf/build.ncl" in

let freetype = import "../freetype/build.ncl" in
let lcms2 = import "../lcms2/build.ncl" in
let libpng = import "../libpng/build.ncl" in
let libjpeg-turbo = import "../libjpeg-turbo/build.ncl" in
let openjpeg = import "../openjpeg/build.ncl" in
let glibc = import "../glibc/build.ncl" in
let gcc-runtime = import "../gcc-runtime/build.ncl" in
let bzip2 = import "../bzip2/build.ncl" in
# In place of ghostscript's bundled zlib (build.sh deletes the copy).
let zlib = import "../zlib/build.ncl" in

let version = "10.08.1" in
{
  name = "ghostscript",
  build_deps = [
    { file = "build.sh" } | Local,
    {
      url = "https://github.com/ArtifexSoftware/ghostpdl-downloads/releases/download/gs10081/ghostscript-%{version}.tar.xz",
      sha256 = "d0fd005b1c4bdefdc7f4810c944854475579cd0d64dfdb4aca45203d8744eca8",
      extract = true,
      strip_prefix = "ghostscript-%{version}",
    } | Source,
    base-build,
    toolchain,
    make,
    pkgconf,
    zlib,
  ],
  runtime_deps = [
    freetype,
    lcms2,
    libpng,
    libjpeg-turbo,
    openjpeg,
    glibc,
    # libstdcpp was for the bundled tesseract OCR (C++), now not built;
    # build.sh fails if gs still needs libstdc++.
    subsetOf gcc-runtime ["libgcc"],
    bzip2,
    zlib,
  ],

  cmd = "./build.sh",

  outputs = {
    # Technically a bunch of misc binaries are shell scripts (i.e. pdf2dsc), but given this package
    # is mostly used as a library + uses of those binaries are likely to bring a shell anyway, we
    # omit the dependency.
    bins = { glob = "usr/bin/*", allow_missing_interpreter = true } | OutputBin,

    ghostscript_data = { glob = "usr/share/ghostscript/**" } | OutputData,
    mans = { glob = "usr/share/man/**" } | OutputData,
  },
  attrs =
    {
      upstream_version = version,
      license_spdx = "AGPL-3.0-only",
      source_provenance = {
        category = 'GithubRepo,
        owner = "ArtifexSoftware",
        repo = "ghostpdl-downloads",
      },
    } | Attrs,

  tests = {
    smoketest = standaloneTest "/usr/bin/gs --version",
  },
} | BuildSpec
