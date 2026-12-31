let { Attrs, BuildSpec, Local, OutputBin, OutputData, Source, Test, .. } = import "minimal.ncl" in
let bash-bootstrap = import "../bash-bootstrap/build.ncl" in
let base-build = import "../base-build/build.ncl" in
let diffutils = import "../diffutils/build.ncl" in
let python = import "../python/build.ncl" in
let setuptools = import "../setuptools/build.ncl" in
let libarchive = import "../libarchive/build.ncl" in
let file = import "../file/build.ncl" in
let version = "344" in
{
  name = "diffoscope",
  build_deps = [
    { file = "build.sh" } | Local,
    {
      url = "gs://minimal-staging-archives/diffoscope-%{version}.tar.gz",
      sha256 = "37e2191e5ea565e2feacfb8caa9e8761963224ec6008b1b4383f672bb6a5a4de"
    } | Source,
    # diffoscope's two required Python modules (install_requires in setup.py),
    # both pure Python and shipped in its site-packages.
    {
      url = "https://files.pythonhosted.org/packages/source/l/libarchive-c/libarchive_c-5.3.tar.gz",
      sha256 = "5ddb42f1a245c927e7686545da77159859d5d4c6d00163c59daff4df314dae82",
    } | Source,
    {
      url = "https://files.pythonhosted.org/packages/source/p/python-magic/python-magic-0.4.27.tar.gz",
      sha256 = "c1ba14b08e4a5f5c31a302b7721239695b2f0f058d125bd5ce1ee36b9d9d3c3b",
    } | Source,
    base-build,
    setuptools,
  ],
  runtime_deps = [
    python,
    # diffoscope imports python's libarchive-c at STARTUP, which dlopens the
    # native libarchive.so — without it every invocation dies with
    # "undefined symbol: archive_version_number" (found by repro-lab's
    # rc-tools, which invokes every tool instead of trusting `command -v`).
    libarchive,
    file,
  ],

  cmd = "./build.sh",
  build_args = {
    include version,
  },
  outputs = {
    diffoscope = { glob = "usr/bin/diffoscope*" } | OutputBin,
    site_packages = { glob = "usr/lib/python*/site-packages/**/*" } | OutputData,
  },
  attrs =
    {
      upstream_version = version,
      # diffoscope, then libarchive-c (CC0) and python-magic (MIT; its compat.py
      # comes from file, BSD-2-Clause-Darwin).
      license_spdx = "GPL-3.0-or-later AND CC0-1.0 AND MIT AND BSD-2-Clause-Darwin",
    } | Attrs,

  tests = {
    smoketest =
      {
        class = 'Standalone,
        test_deps = [bash-bootstrap],
        cmds = [["/usr/bin/bash", "-c", "/usr/bin/diffoscope --version"]],
      } | Test,
    # A real comparison: identifies both files through python-magic, exits 1 and
    # prints the changed line.
    compares_files =
      {
        class = 'Standalone,
        test_deps = [bash-bootstrap, diffutils],
        cmds = [
          [
            "/usr/bin/bash",
            "-euc",
            m%"
              printf 'same\nold\n' > a
              printf 'same\nnew\n' > b
              rc=0
              out=$(/usr/bin/diffoscope a b) || rc=$?
              printf '%s\n' "$out"
              [ "$rc" -eq 1 ]
              case "$out" in *-old*+new*) ;; *) exit 1 ;; esac
            "%
          ],
        ],
      } | Test,
  },
} | BuildSpec
