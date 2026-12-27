let { Attrs, BuildSpec, Local, OutputBin, OutputData, OutputLib, Test, .. } = import "minimal.ncl" in
let alsa-lib = import "../alsa-lib/build.ncl" in
let bash-bootstrap = import "../bash-bootstrap/build.ncl" in
let coreutils = import "../coreutils/build.ncl" in
let fontconfig = import "../fontconfig/build.ncl" in
let freetype = import "../freetype/build.ncl" in
let giflib = import "../giflib/build.ncl" in
let glibc = import "../glibc/build.ncl" in
let grep = import "../grep/build.ncl" in
let jdk-25-full = import "../jdk-25-full/build.ncl" in
let lcms2 = import "../lcms2/build.ncl" in
let libjpeg-turbo = import "../libjpeg-turbo/build.ncl" in
let libpng = import "../libpng/build.ncl" in
let libx11 = import "../libx11/build.ncl" in
let libxext = import "../libxext/build.ncl" in
let libxi = import "../libxi/build.ncl" in
let libxrender = import "../libxrender/build.ncl" in
let libxtst = import "../libxtst/build.ncl" in
let zlib = import "../zlib/build.ncl" in

# jdk-25: the current Java LTS line, a complete JDK. It is jdk-25-full (where
# OpenJDK is built from source, and where the version is bumped) copied file for
# file without lib/src.zip, the Java source of the class library. IDEs and
# debuggers that show it take `jdk-25-src` as well, which puts it back in place.
{
  name = "jdk-25",
  build_deps = [
    { file = "build.sh" } | Local,
    bash-bootstrap,
    coreutils,
    jdk-25-full,
  ],
  # The same as jdk-25-full's: java loads libz; AWT, sound, font and image code
  # load the rest.
  runtime_deps = [
    glibc,
    zlib,
    freetype,
    fontconfig, # libfontmanager dlopens libfontconfig at run time
    libpng,
    giflib,
    libjpeg-turbo,
    lcms2,
    alsa-lib,
    libx11,
    libxext,
    libxi,
    libxrender,
    libxtst,
  ],

  cmd = "./build.sh",

  outputs = {
    bins = { glob = "usr/bin/*" } | OutputBin,

    jvm_bins = { glob = "usr/lib/jvm/bin/*" } | OutputBin,
    jvm_libs = { glob = "usr/lib/jvm/lib/**/*.so*" } | OutputLib,
    jvm_libdata = { glob = "usr/lib/jvm/lib/**", allow_executable = true } | OutputData,

    jvm_data = { glob = "usr/lib/jvm/{jmods,conf,legal}/**" } | OutputData,
    jvm_release = { glob = "usr/lib/jvm/release" } | OutputData,
    jvm_includes = { glob = "usr/lib/jvm/include/**" } | OutputData,
  },

  attrs =
    {
      upstream_version = jdk-25-full.attrs.upstream_version,
      license_spdx = jdk-25-full.attrs.license_spdx,
      source_provenance = jdk-25-full.attrs.source_provenance,
    } | Attrs,

  # jdk-25-full runs the whole suite on the same files. These are the ones the
  # copy itself could break.
  tests = {
    # The CDS archives are checked against the runtime image they were made from.
    cds =
      {
        class = 'Standalone,
        test_deps = [bash-bootstrap],
        cmds = [
          ["/usr/bin/java", "-Xshare:on", "-version"],
        ],
      } | Test,

    # jlink re-hashes every file of each module it links and refuses a changed one.
    jlink_from_runtime =
      {
        class = 'Standalone,
        test_deps = [bash-bootstrap],
        cmds = [
          ["/bin/bash", "-c", "jlink --add-modules java.base,jdk.compiler --output $PWD/rt && $PWD/rt/bin/java -version"],
        ],
      } | Test,

    javac_compile =
      {
        class = 'Standalone,
        test_deps = [bash-bootstrap],
        cmds = [
          ["/bin/bash", "-c", "echo 'public class Hi { public static void main(String[] a) { System.out.println(\"ok\"); } }' > Hi.java && javac Hi.java && [ \"$(java Hi)\" = ok ]"],
        ],
      } | Test,

    # The shipped cacerts and blocked.certs. jlink's hash check exempts cacerts.
    cve_2026_111943 =
      {
        class = 'Standalone,
        test_deps = [bash-bootstrap, coreutils, grep],
        cmds = [
          ["/bin/bash", "-c", "set -eu; ks=$(keytool -list -cacerts -storepass changeit -v 2>&1); n=$(grep -c '^Alias name:' <<< \"$ks\"); echo \"cacerts entries: $n\"; [ \"$n\" -ge 80 ]; if grep -E 'SHA256: (86:A1:EC:BA:08:9C:4A:8D|D7:A7:A0:FB:5D:7E:27:31|25:30:CC:8E:98:32:15:02)' <<< \"$ks\"; then echo 'distrusted or omitted root still in cacerts'; exit 1; fi; bc=/usr/lib/jvm/lib/security/blocked.certs; head -n 1 $bc | grep -qx 'Algorithm=SHA-256'; grep -qx 37E866582D43C35D7C17D47794B974F291B3047B868DC123382477F7A08AEFA8 $bc"],
        ],
      } | Test,

    without_src_zip =
      {
        class = 'Standalone,
        test_deps = [bash-bootstrap],
        cmds = [
          ["/bin/bash", "-c", "[ ! -e /usr/lib/jvm/lib/src.zip ]"],
        ],
      } | Test,
  },
} | BuildSpec
