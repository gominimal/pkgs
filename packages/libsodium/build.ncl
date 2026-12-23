let { Attrs, BuildSpec, Local, OutputData, OutputLib, Source, Test, .. } = import "minimal.ncl" in
let base = import "../base/build.ncl" in
let make = import "../make/build.ncl" in
let toolchain = import "../toolchain/build.ncl" in
let glibc = import "../glibc/build.ncl" in

let version = "1.0.23" in
{
  name = "libsodium",
  build_deps = [
    { file = "build.sh" } | Local,
    {
      url = "https://github.com/jedisct1/libsodium/releases/download/%{version}-RELEASE/libsodium-%{version}.tar.gz",
      sha256 = "3d2f0e57f91774f36cc4d71d698a8f5c585ba7f94fe0ecf721cb82e4d6a11a86",
      extract = true,
      # The 1.0.23 release tarball's top-level directory is "libsodium-1,0,23"
      # (commas, not dots).
      strip_prefix = "libsodium-1,0,23",
    } | Source,
    base,
    make,
    toolchain,
  ],
  runtime_deps = [
    glibc,
  ],

  cmd = "./build.sh",

  outputs = {
    libs = { glob = "usr/lib/libsodium.so*" } | OutputLib,
    includes = { glob = "usr/include/**" } | OutputData,
    pkgconfig = { glob = "usr/lib/pkgconfig/libsodium.pc" } | OutputData,
  },

  attrs =
    {
      upstream_version = version,
      license_spdx = "ISC",
      repology_project = "libsodium",
      source_provenance = {
        category = 'GithubRepo,
        owner = "jedisct1",
        repo = "libsodium",
      },
    } | Attrs,

  tests = {
    # A sealed box and a signature hold, and stop holding when one bit changes.
    tamper_detected =
      {
        class = 'Standalone,
        test_deps = [base, toolchain],
        cmds = [
          [
            "/bin/bash",
            "-c",
            m%"
              set -eu
              refuse() { if "$@"; then echo "accepted but must be refused: $*" >&2; exit 1; fi; }
              cat > test.c <<'C'
              #include <sodium.h>
              #include <string.h>

              int main(void) {
                unsigned char key[crypto_secretbox_KEYBYTES], nonce[crypto_secretbox_NONCEBYTES];
                unsigned char msg[] = "payload", out[sizeof msg], box[sizeof msg + crypto_secretbox_MACBYTES];
                unsigned char pk[crypto_sign_PUBLICKEYBYTES], sk[crypto_sign_SECRETKEYBYTES], sig[crypto_sign_BYTES];
                if (sodium_init() < 0) return 1;
                crypto_secretbox_keygen(key);
                randombytes_buf(nonce, sizeof nonce);
                crypto_secretbox_easy(box, msg, sizeof msg, nonce, key);
                if (crypto_secretbox_open_easy(out, box, sizeof box, nonce, key) || memcmp(out, msg, sizeof msg)) return 2;
                box[0] ^= 1;
                if (!crypto_secretbox_open_easy(out, box, sizeof box, nonce, key)) return 3;
                crypto_sign_keypair(pk, sk);
                crypto_sign_detached(sig, NULL, msg, sizeof msg, sk);
                if (crypto_sign_verify_detached(sig, msg, sizeof msg, pk)) return 4;
                msg[0] ^= 1;
                if (!crypto_sign_verify_detached(sig, msg, sizeof msg, pk)) return 5;
                return 0;
              }
              C
              gcc test.c -lsodium -o test
              ./test
            "%,
          ],
        ],
      } | Test,
  },
} | BuildSpec
