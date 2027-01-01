let { Attrs, BuildSpec, Local, OutputData, OutputLib, Source, Test, .. } = import "minimal.ncl" in
let base-build = import "../base-build/build.ncl" in
let bash-bootstrap = import "../bash-bootstrap/build.ncl" in
let coreutils = import "../coreutils/build.ncl" in
let cmake = import "../cmake/build.ncl" in
let make = import "../make/build.ncl" in
let toolchain = import "../toolchain/build.ncl" in
let pkgconf = import "../pkgconf/build.ncl" in
let glibc = import "../glibc/build.ncl" in
let openssl = import "../openssl/build.ncl" in
let zlib = import "../zlib/build.ncl" in

let version = "1.72.0" in
{
  name = "nghttp2",
  build_deps = [
    { file = "build.sh" } | Local,
    {
      url = "https://github.com/nghttp2/nghttp2/releases/download/v%{version}/nghttp2-%{version}.tar.gz",
      sha256 = "443b05d6cae9ffe934257d350c6fb93a68d0a082503f09030a08f4b32d798dcd",
      extract = true,
      strip_prefix = "nghttp2-%{version}",
    } | Source,
    base-build,
    cmake,
    make,
    toolchain,
    pkgconf,
    openssl,
    zlib,
  ],
  runtime_deps = [
    glibc,
    openssl,
    zlib,
  ],

  cmd = "./build.sh",

  outputs = {
    libs = { glob = "usr/lib/libnghttp2.so*" } | OutputLib,
    includes = { glob = "usr/include/nghttp2/**" } | OutputData,
    pkgconfig = { glob = "usr/lib/pkgconfig/libnghttp2.pc" } | OutputData,
    cmake_data = { glob = "usr/lib/cmake/nghttp2/**" } | OutputData,
  },

  attrs =
    {
      upstream_version = version,
      license_spdx = "MIT",
      repology_project = "nghttp2",
      source_provenance = {
        category = 'GithubRepo,
        owner = "nghttp2",
        repo = "nghttp2",
      },
    } | Attrs,

  tests = {
    # The server side accepts a client preface and refuses a damaged one.
    client_preface =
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
              #include <nghttp2/nghttp2.h>
              #include <string.h>

              static int on_frame(nghttp2_session *session, const nghttp2_frame *frame, void *settings) {
                (void)session;
                if (frame->hd.type == NGHTTP2_SETTINGS) *(int *)settings = 1;
                return 0;
              }

              /* mem_recv2 also returns len for input it answers with GOAWAY, so note the SETTINGS frame. */
              static nghttp2_ssize feed(const uint8_t *data, size_t len, int *settings) {
                nghttp2_session_callbacks *cb;
                nghttp2_session *server;
                nghttp2_session_callbacks_new(&cb);
                nghttp2_session_callbacks_set_on_frame_recv_callback(cb, on_frame);
                *settings = 0;
                nghttp2_session_server_new(&server, cb, settings);
                return nghttp2_session_mem_recv2(server, data, len);
              }

              int main(void) {
                nghttp2_session_callbacks *cb;
                nghttp2_session *client;
                const uint8_t *out;
                uint8_t buf[256];
                int settings;
                nghttp2_session_callbacks_new(&cb);
                nghttp2_session_client_new(&client, cb, NULL);
                nghttp2_submit_settings(client, NGHTTP2_FLAG_NONE, NULL, 0);
                /* The client preface: the 24-byte magic, then a SETTINGS frame. */
                nghttp2_ssize len = nghttp2_session_mem_send2(client, &out);
                if (len < 24 || len > 200) return 1;
                memcpy(buf, out, len);
                nghttp2_ssize more = nghttp2_session_mem_send2(client, &out);
                if (more < 0 || more > 56) return 2;
                memcpy(buf + len, out, more);
                len += more;
                if (feed(buf, len, &settings) != len || !settings) return 3;
                buf[0] ^= 1;
                if (feed(buf, len, &settings) != NGHTTP2_ERR_BAD_CLIENT_MAGIC || settings) return 4;
                return 0;
              }
              C
              gcc test.c -lnghttp2 -o test
              ./test
            "%,
          ],
        ],
      } | Test,
  },
} | BuildSpec
