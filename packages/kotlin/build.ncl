let { Attrs, BuildSpec, Local, OutputBin, OutputData, Source, Test, .. } = import "minimal.ncl" in
let base-build = import "../base-build/build.ncl" in
let bash-bootstrap = import "../bash-bootstrap/build.ncl" in
let grep = import "../grep/build.ncl" in
let bash = import "../bash/build.ncl" in
let coreutils = import "../coreutils/build.ncl" in
let jdk = import "../jdk/build.ncl" in
let unzip = import "../unzip/build.ncl" in

let version = "2.5.0" in
{
  name = "kotlin",
  # Kotlin compiler (kotlinc) and runner. Upstream's kotlin-compiler zip is
  # pure JVM (bash launchers + jars), so it is architecture-independent.
  #
  # Prebuilt, not built from source: the compiler builds with Gradle and
  # bootstraps from an earlier Kotlin release, resolving several hundred
  # artifacts from Maven Central / JetBrains repositories, so a hermetic
  # source build is not possible today. Same shape as maven / gradle / jdtls.
  build_deps = [
    { file = "build.sh" } | Local,
    {
      url = "https://github.com/JetBrains/kotlin/releases/download/v%{version}/kotlin-compiler-%{version}.zip",
      sha256 = "eed3e0c994d7588d27f74e80c5623a97118006d78ed2c5bb756af97903815a27",
    } | Source,
    base-build,
    unzip,
  ],
  runtime_deps = [
    bash, # the launchers are bash scripts (#!/usr/bin/env bash, BASH_SOURCE, [[ =~ ]])
    coreutils, # env, uname, dirname, readlink, basename in the launchers
    jdk,
  ],

  cmd = "./build.sh",
  build_args = {
    include version,
  },

  outputs = {
    bins = { glob = "usr/bin/*" } | OutputBin,
    launchers = { glob = "usr/share/kotlin/bin/*" } | OutputBin,
    kotlin_home = { glob = "usr/share/kotlin/**", allow_executable = true } | OutputData,
  },

  attrs =
    {
      upstream_version = version,
      license_spdx = "Apache-2.0",
      binary_from = "https://github.com/JetBrains/kotlin/releases",
      source_provenance = {
        category = 'GithubRepo,
        owner = "JetBrains",
        repo = "kotlin",
      },
    } | Attrs,

  tests = {
    kotlinc_version =
      {
        class = 'Standalone,
        test_deps = [bash-bootstrap, grep],
        cmds = [
          ["/bin/bash", "-c", "kotlinc -version 2>&1 | grep -qF 'kotlinc-jvm %{version}'"],
        ],
      } | Test,

    # Compile a program, bundle the stdlib, and run the jar on the plain JVM.
    # Fully offline: the stdlib comes from the distribution's lib/.
    compile_and_run =
      {
        class = 'Standalone,
        test_deps = [bash-bootstrap, grep],
        cmds = [
          ["/bin/bash", "-c", "printf 'fun main() {\\n    val xs = listOf(1, 2, 3)\\n    println(\"sum=${xs.sum()}\")\\n}\\n' > hello.kt"],
          ["/bin/bash", "-c", "kotlinc hello.kt -include-runtime -d hello.jar"],
          ["/bin/bash", "-c", "java -jar hello.jar | grep -qx 'sum=6'"],
        ],
      } | Test,
  },
} | BuildSpec
