let { BuildSpec, Test, .. } = import "minimal.ncl" in
let bash-bootstrap = import "../bash-bootstrap/build.ncl" in
let qwen-code = import "../qwen-code/build.ncl" in

# This package names the Qwen Code agent bundle. It builds nothing and owns no
# files; its runtime deps are its entire content. The Minimal integration
# package joins runtime_deps when it exists.
{
  name = "qwen",
  build_deps = [],
  runtime_deps = [qwen-code],
  cmd = "",
  outputs = {},

  tests = {
    binary_present =
      {
        class = 'Standalone,
        test_deps = [bash-bootstrap],
        cmds = [
          ["/bin/bash", "-c", "test -x /usr/bin/qwen"],
          ["/bin/bash", "-c", "test -f /etc/qwen-code/system-defaults.json"],
        ],
      } | Test,
  },
} | BuildSpec
