let { Attrs, BuildSpec, Local, OutputData, OutputLib, Source, Test, .. } = import "minimal.ncl" in
let bash-bootstrap = import "../bash-bootstrap/build.ncl" in
let base-bootstrap = import "../base-bootstrap/build.ncl" in
let make = import "../make/build.ncl" in
let toolchain = import "../toolchain/build.ncl" in
let glibc = import "../glibc/build.ncl" in

# libmpdec, the C library of the mpdecimal project: arbitrary-precision decimal
# arithmetic. CPython's _decimal extension links it. The C++ wrapper (libmpdec++)
# is switched off: nothing here uses it, and it would add libstdc++ to the
# runtime closure of every python user.
let version = "4.0.1" in
{
  name = "libmpdec",
  build_deps = [
    { file = "build.sh" } | Local,
    {
      # Mirror of https://www.bytereef.org/software/mpdecimal/releases/mpdecimal-4.0.1.tar.gz
      # (sha256 as published on https://www.bytereef.org/mpdecimal/download.html).
      url = "gs://minimal-staging-archives/mpdecimal-%{version}.tar.gz",
      sha256 = "96d33abb4bb0070c7be0fed4246cd38416188325f820468214471938545b1ac8"
    } | Source,
    base-bootstrap,
    make,
    toolchain,
  ],
  runtime_deps = [
    glibc,
  ],

  cmd = "./build.sh",
  build_args = {
    include version,
  },
  outputs = {
    libs = { glob = "usr/lib/libmpdec.so*" } | OutputLib,
    pkgconfigs = { glob = "usr/lib/pkgconfig/libmpdec.pc" } | OutputData,
    includes = { glob = "usr/include/mpdecimal.h" } | OutputData,
    mans = { glob = "usr/share/man/man3/**" } | OutputData,
    licenses = { glob = "usr/share/doc/mpdecimal/**" } | OutputData,
  },

  attrs =
    {
      upstream_version = version,
      license_spdx = "BSD-2-Clause",
      repology_project = "mpdecimal",
      source_provenance = {
        category = 'Website,
        homepage = "https://www.bytereef.org/mpdecimal/",
        downloads_page = "https://www.bytereef.org/mpdecimal/download.html",
      },
    } | Attrs,

  tests = {
    # Links the shared library and computes: 1/3 to 30 digits, and 2^200 exactly.
    smoketest =
      {
        class = 'Standalone,
        test_deps = [bash-bootstrap, toolchain],
        cmds = [
          [
            "/usr/bin/bash",
            "-c",
            m%%"
              set -e
              gcc -x c - -o t -lmpdec -lm <<'EOF'
              #include <mpdecimal.h>
              #include <string.h>
              static int eq(const mpd_t *x, const char *want) {
                char *s = mpd_to_sci(x, 1);
                int ok = s && strcmp(s, want) == 0;
                mpd_free(s);
                return ok;
              }
              int main(void) {
                mpd_context_t ctx;
                mpd_init(&ctx, 30);
                mpd_t *a = mpd_new(&ctx), *b = mpd_new(&ctx), *r = mpd_new(&ctx);
                mpd_set_string(a, "1", &ctx);
                mpd_set_string(b, "3", &ctx);
                mpd_div(r, a, b, &ctx);
                if (!eq(r, "0.333333333333333333333333333333")) return 1;
                mpd_init(&ctx, 100);
                mpd_set_string(a, "2", &ctx);
                mpd_set_string(b, "200", &ctx);
                mpd_pow(r, a, b, &ctx);
                if (!eq(r, "1606938044258990275541962092341162602522202993782792835301376")) return 2;
                return strcmp(mpd_version(), MPD_VERSION) == 0 ? 0 : 3;
              }
              EOF
              ./t
            "%%
          ],
        ],
      } | Test,
  },
} | BuildSpec
