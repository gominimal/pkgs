let { Attrs, BuildSpec, Local, OutputData, Test, .. } = import "minimal.ncl" in
let bash-bootstrap = import "../bash-bootstrap/build.ncl" in
let coreutils = import "../coreutils/build.ncl" in
let grep = import "../grep/build.ncl" in
let jdk-25 = import "../jdk-25/build.ncl" in
let jdk-25-full = import "../jdk-25-full/build.ncl" in

# The Java source of jdk-25's class library, at /usr/lib/jvm/lib/src.zip, where
# IDEs and debuggers look for it. Add it next to jdk-25 to step into or browse
# the JDK's own code.
{
  name = "jdk-25-src",
  build_deps = [
    { file = "build.sh" } | Local,
    bash-bootstrap,
    coreutils,
    jdk-25-full,
  ],
  runtime_deps = [],

  cmd = "./build.sh",

  outputs = {
    src_zip = { glob = "usr/lib/jvm/lib/src.zip" } | OutputData,
  },

  attrs =
    {
      upstream_version = jdk-25-full.attrs.upstream_version,
      license_spdx = jdk-25-full.attrs.license_spdx,
      source_provenance = jdk-25-full.attrs.source_provenance,
    } | Attrs,

  tests = {
    beside_the_jdk =
      {
        class = 'Standalone,
        test_deps = [bash-bootstrap, grep, jdk-25],
        cmds = [
          ["/bin/bash", "-c", "jar tf /usr/lib/jvm/lib/src.zip | grep -qx java.base/java/lang/Object.java"],
        ],
      } | Test,
  },
} | BuildSpec
