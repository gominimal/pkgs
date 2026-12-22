# Imported from Wolfi `esbuild` by `pkgmgr import-wolfi` (go build),
# with outputs + runtime_deps refined from a verified `minimal package` build.
let { Attrs, BuildSpec, Local, Needs, OutputBin, Source, Test, .. } = import "minimal.ncl" in
let base-build = import "../base-build/build.ncl" in
let bash-bootstrap = import "../bash-bootstrap/build.ncl" in
let coreutils = import "../coreutils/build.ncl" in
let grep = import "../grep/build.ncl" in
let go = import "../go/build.ncl" in
let toolchain = import "../toolchain/build.ncl" in
let glibc = import "../glibc/build.ncl" in
let version = "0.28.2" in
{
  name = "esbuild",
  build_deps = [
    { file = "build.sh" } | Local,
    {
      url = "gs://minimal-staging-archives/evanw/esbuild/v%{version}.tar.gz",
      sha256 = "300162f899361d9f0263065f8728ef9086dcfc1a3d36bcbc4e0abe5de9c58bf8",
      extract = true,
      strip_prefix = "esbuild-%{version}",
    } | Source,
    base-build,
    go,
    toolchain,
  ],
  needs =
    {
      dns = {},
      internet = {},
    } | Needs,
  cmd = "./build.sh",
  outputs = {
    esbuild = { glob = "usr/bin/esbuild" } | OutputBin,
  },
  runtime_deps = [glibc],
  attrs =
    {
      upstream_version = version,
      source_provenance = { category = 'GithubRepo, owner = "evanw", repo = "esbuild" },
      license_spdx = "MIT",
    } | Attrs,
  tests = {
    smoke =
      {
        class = 'Standalone,
        test_deps = [bash-bootstrap, coreutils, grep],
        cmds = [
          # Smoke test ported from the Wolfi recipe's test block.
          ["/bin/bash", "-c", "esbuild --version"],
          ["/bin/bash", "-c", "esbuild --help"],
          ["/bin/bash", "-c", "set -euo pipefail\n\n# Create a JS file with some content that can be minified\necho 'const   x   =   1;   console.log(  x  )' > /tmp/minify-input.js\nesbuild /tmp/minify-input.js --minify --outfile=/tmp/minify-output.js\n\n# Verify the minified output is smaller than the input\ninput_size=$(wc -c < /tmp/minify-input.js)\noutput_size=$(wc -c < /tmp/minify-output.js)\nif [ \"$output_size\" -ge \"$input_size\" ]; then\n  echo \"FAIL: Minified output ($output_size bytes) should be smaller than input ($input_size bytes)\"\n  exit 1\nfi\necho \"SUCCESS: Minified from $input_size to $output_size bytes\""],
          ["/bin/bash", "-c", "set -euo pipefail\n\n# Create a TypeScript file with type annotations\necho 'const x: number = 1; console.log(x)' > /tmp/input.ts\nesbuild /tmp/input.ts --outfile=/tmp/ts-output.js\n\n# Verify the output contains the JS code without type annotations\ngrep -F 'console.log' /tmp/ts-output.js\n\n# Verify type annotation was stripped\nif grep -F ': number' /tmp/ts-output.js; then\n  echo \"FAIL: TypeScript type annotation was not stripped\"\n  exit 1\nfi\necho \"SUCCESS: TypeScript transformed to JavaScript\""],
        ],
      } | Test,
  },
} | BuildSpec
