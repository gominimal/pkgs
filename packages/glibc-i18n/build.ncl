let { Attrs, BuildSpec, Local, OutputData, Test, .. } = import "minimal.ncl" in
let base = import "../base/build.ncl" in
let bash-bootstrap = import "../bash-bootstrap/build.ncl" in
let glibc = import "../glibc/sources.ncl" in
let gzip = import "../gzip/build.ncl" in
let patch = import "../patch/build.ncl" in

# glibc's locale and charmap sources (/usr/share/i18n), which only `localedef`
# reads. Add this package to compile a locale that glibc does not ship (it ships
# en_US, en_US.UTF-8 and C.UTF-8). The files come from glibc's own source and
# patches, so they match it without compiling anything.
{
  name = "glibc-i18n",
  build_deps =
    glibc.files
    @ [
      { file = "build.sh" } | Local,
      base,
      patch,
    ],
  runtime_deps = [
    gzip, # localedef runs it to read the compressed charmaps
  ],

  cmd = "./build.sh",
  build_args = {
    version = glibc.version,
  },

  outputs = {
    charmaps = { glob = "usr/share/i18n/charmaps/**" } | OutputData,
    locales = { glob = "usr/share/i18n/locales/**" } | OutputData,
  },

  attrs =
    {
      upstream_version = glibc.version,
      license_spdx = "(GPL-2.0-only AND LGPL-2.1-only)",
      repology_project = "glibc",
      source_provenance = {
        category = 'GnuProject,
        name = "glibc",
      },
    } | Attrs,

  tests = {
    # Checked with bash (German writes 1.5 as 1,5) and not with `locale`: Ubuntu
    # hosts have an AppArmor profile for /usr/bin/locale that also applies in the
    # sandbox and stops it reading locales outside the system path.
    compiles_a_locale =
      {
        class = 'Standalone,
        test_deps = [bash-bootstrap],
        cmds = [
          ["/bin/bash", "-c", "localedef --no-archive -i de_DE -f ISO-8859-1 ./de_DE.iso88591 && [ \"$(LOCPATH=$PWD LC_ALL=de_DE.ISO-8859-1 /bin/bash -c 'printf %.1f 1,5')\" = 1,5 ]"],
        ],
      } | Test,
  },
} | BuildSpec
