let { Attrs, BuildSpec, Local, OutputData, OutputLib, Source, Test, .. } = import "minimal.ncl" in
let base = import "../base/build.ncl" in
let bash-bootstrap = import "../bash-bootstrap/build.ncl" in
let coreutils = import "../coreutils/build.ncl" in
let cmake = import "../cmake/build.ncl" in
let make = import "../make/build.ncl" in
let toolchain = import "../toolchain/build.ncl" in
let pkgconf = import "../pkgconf/build.ncl" in
let glibc = import "../glibc/build.ncl" in
let openssl = import "../openssl/build.ncl" in
let zlib = import "../zlib/build.ncl" in
let patch = import "../patch/build.ncl" in

# libssh2's last release is 1.11.1 (2024-10-16). Ten CVEs have been fixed
# upstream SINCE it — one CRITICAL, seven HIGH, one MEDIUM — and there is no
# newer release to move to. Repology confirms the whole ecosystem sits on
# 1.11.1: Arch, Fedora rawhide, Debian sid, Alpine edge, Homebrew, Nix.
#
# The industry answer is to stay on the released tarball and carry the upstream
# commits as patches; Debian ships exactly this as 1.11.1-6. Each file below is
# the verbatim upstream commit, and its `From <sha>` header matches the fix
# commit the corresponding advisory names, unless its own comment
# says otherwise.
#
# Pinning to a master commit was the alternative and is worse: same fixes, plus
# ~199 commits of unreleased drift and master's default change disabling SHA1
# hostkey methods.
let version = "1.11.1" in
{
  name = "libssh2",
  build_deps = [
    { file = "build.sh" } | Local,
    {
      url = "https://github.com/libssh2/libssh2/archive/refs/tags/libssh2-%{version}.tar.gz",
      sha256 = "82b35c61c78b475647bdc981a183c5b5ab0d979e1caee94186e8f9150f2b0d0d",
      extract = true,
      strip_prefix = "libssh2-libssh2-%{version}",
    } | Source,
    # Security backports, listed in the order build.sh applies them. That order
    # is Debian's series order and is load-bearing: 66032/15661 both touch
    # src/sftp.c, 55200/66035 both touch src/transport.c, and 66034/58050/58051
    # all touch src/publickey.c.
    { file = "CVE-2026-7598.patch" } | Local,
    { file = "CVE-2025-15661.patch" } | Local,
    { file = "CVE-2026-55199.patch" } | Local,
    { file = "CVE-2026-55200.patch" } | Local,
    # NOT a CVE fix — a PREREQUISITE. CVE-2025-15661's sftp.c hunk calls
    # `LIBSSH2_UNCONST()`, a macro that does not exist in 1.11.1; it arrived
    # later in upstream 606c102e. Without it the tree patches cleanly and then
    # fails to COMPILE (`implicit declaration of function 'LIBSSH2_UNCONST'`).
    # Debian carries it at this same position for the same reason.
    { file = "libssh-unconst-backport.patch" } | Local,
    { file = "CVE-2026-66032.patch" } | Local,
    { file = "CVE-2026-66033.patch" } | Local,
    { file = "CVE-2026-66034.patch" } | Local,
    { file = "CVE-2026-66035.patch" } | Local,
    { file = "CVE-2026-58050.patch" } | Local,
    { file = "CVE-2026-58051.patch" } | Local,
    # OSS-Fuzz OSV-2025-90 and OSV-2025-92: a NULL dereference of
    # kex->exchange_keys during key exchange, so a server can crash the client.
    # Upstream 631e2f82 (one line in src/kex.c), not in any release.
    { file = "OSV-2025-90.patch" } | Local,
    # Needed with the patch above, which alone lets a server skip the key
    # exchange. Upstream 22bba2ef, backported (NOT verbatim: the patch header
    # says what differs). kex-marker-test.c, run by build.sh, covers both.
    { file = "GHSA-92x4-f995-pjxq.patch" } | Local,
    { file = "kex-marker-test.c" } | Local,
    base,
    cmake,
    make,
    toolchain,
    pkgconf,
    patch,
    openssl,
    zlib,
  ],
  runtime_deps = [
    glibc,
    openssl,
    zlib,
  ],

  cmd = "./build.sh",
  # build.sh stamps this into include/libssh2.h (the tag archive says "<version>_DEV").
  build_args = {
    include version,
  },

  outputs = {
    libs = { glob = "usr/lib/libssh2.so*" } | OutputLib,
    includes = { glob = "usr/include/libssh2*.h" } | OutputData,
    pkgconfig = { glob = "usr/lib/pkgconfig/libssh2.pc" } | OutputData,
    cmake_data = { glob = "usr/lib/cmake/libssh2/**" } | OutputData,
    mans = { glob = "usr/share/man/**" } | OutputData,
  },

  attrs =
    {
      upstream_version = version,
      license_spdx = "BSD-3-Clause",
      repology_project = "libssh2",
      source_provenance = {
        category = 'GithubRepo,
        owner = "libssh2",
        repo = "libssh2",
      },
    } | Attrs,

  tests = {
    # known_hosts: the recorded key matches, a changed key and an unknown host do not.
    known_hosts =
      {
        class = 'Standalone,
        test_deps = [bash-bootstrap, coreutils, toolchain],
        cmds = [
          [
            "/bin/bash",
            "-c",
            m%"
              set -eu
              cat > test.c <<'C'
              #include <libssh2.h>
              #include <string.h>

              #define KEY_A "AAAAC3NzaC1lZDI1NTE5AAAAIAEBAQEBAQEBAQEBAQEBAQEBAQEBAQEBAQEBAQEBAQEB"
              #define KEY_B "AAAAC3NzaC1lZDI1NTE5AAAAIAICAgICAgICAgICAgICAgICAgICAgICAgICAgICAgIC"

              static int check(LIBSSH2_KNOWNHOSTS *hosts, const char *host, const char *key) {
                struct libssh2_knownhost *found;
                return libssh2_knownhost_check(hosts, host, key, strlen(key),
                  LIBSSH2_KNOWNHOST_TYPE_PLAIN | LIBSSH2_KNOWNHOST_KEYENC_BASE64, &found);
              }

              int main(void) {
                const char *line = "server.test ssh-ed25519 " KEY_A;
                if (libssh2_init(0)) return 1;
                LIBSSH2_SESSION *session = libssh2_session_init();
                LIBSSH2_KNOWNHOSTS *hosts = libssh2_knownhost_init(session);
                if (libssh2_knownhost_readline(hosts, line, strlen(line), LIBSSH2_KNOWNHOST_FILE_OPENSSH)) return 2;
                if (check(hosts, "server.test", KEY_A) != LIBSSH2_KNOWNHOST_CHECK_MATCH) return 3;
                if (check(hosts, "server.test", KEY_B) != LIBSSH2_KNOWNHOST_CHECK_MISMATCH) return 4;
                if (check(hosts, "other.test", KEY_A) != LIBSSH2_KNOWNHOST_CHECK_NOTFOUND) return 5;
                return 0;
              }
              C
              gcc test.c -lssh2 -o test
              ./test
            "%,
          ],
        ],
      } | Test,
  },
} | BuildSpec
