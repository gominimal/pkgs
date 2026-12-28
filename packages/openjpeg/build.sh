#!/bin/sh
set -e

# -F0 refuses fuzzy hunks, so a patch that no longer fits fails the build.
patch -Np1 -F0 -i OSV-2025-219.patch    # j2k.c  tile-part index write (91d08b11)
patch -Np1 -F0 -i CVE-2026-6192.patch   # pi.c   packet table size (839936aa)

mkdir -v build
cd       build

case $(uname -m) in
  x86_64)  MARCH="-march=x86-64-v3" ;;
  aarch64) MARCH="-march=armv8-a" ;;
  *)       MARCH="" ;;
esac
export CFLAGS="$MARCH -O2 -pipe -gno-record-gcc-switches -ffile-prefix-map=$(pwd)=/builddir"
export LDFLAGS="-Wl,--build-id=none"
export CXXFLAGS="${CFLAGS}"

cmake -D CMAKE_BUILD_TYPE=Release       \
      -D CMAKE_INSTALL_PREFIX=/usr      \
      -D CMAKE_INSTALL_LIBDIR=/usr/lib  \
      -D BUILD_STATIC_LIBS=OFF ..

make -j$(nproc)

# Regression tests for the two backports, on the library sources built with
# AddressSanitizer (the out-of-bounds write alone need not crash).
mkdir cve-test
cat > cve-test/test.c <<'EOF'
#include "opj_includes.h"

/* CVE-2026-6192: 6 resolutions x 10923 precincts x 65535 layers is
 * 2^32 + 65534 entries. The size must be refused, not wrapped to 65534. */
static int packet_iterator(OPJ_UINT32 layers)
{
    opj_event_mgr_t mgr = {0};
    opj_image_comp_t comp = {0};
    opj_image_t image = {0};
    opj_tccp_t tccp = {0};
    opj_tcp_t tcp = {0};
    opj_cp_t cp = {0};
    opj_pi_iterator_t *pi;
    int i;

    comp.dx = comp.dy = 1;
    image.x1 = 10923 * 64;
    image.y1 = 64;
    image.numcomps = 1;
    image.comps = &comp;
    tccp.numresolutions = 6;
    for (i = 0; i < 6; i++) {
        tccp.prcw[i] = tccp.prch[i] = 6;
    }
    tcp.numlayers = layers;
    tcp.tccps = &tccp;
    cp.tw = cp.th = 1;
    cp.tdx = image.x1;
    cp.tdy = image.y1;
    cp.tcps = &tcp;
    pi = opj_pi_initialise_encode(&image, &cp, 0, FINAL_PASS, &mgr);
    if (!pi) {
        return 0;
    }
    opj_pi_destroy(pi, 1);
    return 1;
}

static size_t encode(const char *name, OPJ_BYTE *buf, size_t size)
{
    opj_cparameters_t p;
    opj_image_cmptparm_t c = {0};
    opj_image_t *image;
    opj_codec_t *codec = opj_create_compress(OPJ_CODEC_J2K);
    opj_stream_t *s = opj_stream_create_default_file_stream(name, OPJ_FALSE);
    FILE *f;
    size_t n;
    int i;

    c.dx = c.dy = 1;
    c.w = c.h = 8;
    c.prec = 8;
    image = opj_image_create(1, &c, OPJ_CLRSPC_GRAY);
    image->x1 = image->y1 = 8;
    for (i = 0; i < 64; i++) {
        image->comps[0].data[i] = i * 3;
    }
    opj_set_default_encoder_parameters(&p);
    p.numresolution = 1;
    p.tcp_numlayers = 1;
    p.cp_disto_alloc = 1;
    if (!opj_setup_encoder(codec, &p, image) ||
            !opj_start_compress(codec, image, s) || !opj_encode(codec, s) ||
            !opj_end_compress(codec, s)) {
        return 0;
    }
    opj_stream_destroy(s);
    opj_destroy_codec(codec);
    opj_image_destroy(image);
    f = fopen(name, "rb");
    n = fread(buf, 1, size, f);
    fclose(f);
    return n;
}

static int decode(const char *name)
{
    opj_dparameters_t p;
    opj_image_t *image = NULL;
    opj_codec_t *codec = opj_create_decompress(OPJ_CODEC_J2K);
    opj_stream_t *s = opj_stream_create_default_file_stream(name, OPJ_TRUE);
    int i, ok;

    opj_set_default_decoder_parameters(&p);
    ok = opj_setup_decoder(codec, &p) && opj_read_header(s, codec, &image) &&
         opj_decode(codec, s, image);
    for (i = 0; ok && i < 64; i++) {
        ok = image->comps[0].data[i] == i * 3;
    }
    opj_image_destroy(image);
    opj_stream_destroy(s);
    opj_destroy_codec(codec);
    return ok;
}

/* OSV-2025-219: one tile in two tile-parts, the second one empty, with a TLM
 * marker that lists only the first and SOT markers that give no count. */
static int more_tile_parts_than_tlm(void)
{
    static const OPJ_BYTE second[] = {
        0xff, 0x90, 0, 10, 0, 0, 0, 0, 0, 14, 1, 0, 0xff, 0x93
    };
    OPJ_BYTE in[4096], tlm[] = { 0xff, 0x55, 0, 9, 0, 0x50, 0, 0, 0, 0, 0 };
    size_t n = encode("one-part.j2k", in, sizeof(in)), sot = 0, len;
    FILE *f;

    if (n == 0 || !decode("one-part.j2k")) {
        printf("encoding or decoding the unmodified file failed\n");
        return 0;
    }
    while (sot + 12 < n && !(in[sot] == 0xff && in[sot + 1] == 0x90)) {
        sot++;
    }
    len = ((size_t)in[sot + 6] << 24) | (in[sot + 7] << 16) |
          (in[sot + 8] << 8) | in[sot + 9];
    if (sot + len + 2 != n) {
        printf("unexpected codestream layout\n");
        return 0;
    }
    memcpy(tlm + 7, in + sot + 6, 4);
    in[sot + 11] = 0;
    f = fopen("two-parts.j2k", "wb");
    fwrite(in, 1, sot, f);
    fwrite(tlm, 1, sizeof(tlm), f);
    fwrite(in + sot, 1, len, f);
    fwrite(second, 1, sizeof(second), f);
    fwrite(in + sot + len, 1, 2, f);
    fclose(f);
    return decode("two-parts.j2k");
}

int main(void)
{
    setvbuf(stdout, NULL, _IONBF, 0);
    if (!packet_iterator(1)) {
        printf("CVE-2026-6192: a valid packet iterator was refused\n");
        return 1;
    }
    if (packet_iterator(65535)) {
        printf("CVE-2026-6192: the packet table size wrapped\n");
        return 1;
    }
    if (!more_tile_parts_than_tlm()) {
        printf("OSV-2025-219: the two-part file did not decode\n");
        return 1;
    }
    printf("openjpeg regression tests passed\n");
    return 0;
}
EOF
SRC=../src/lib/openjp2
gcc -O1 -g -fsanitize=address -fno-omit-frame-pointer -I src/lib/openjp2 -I $SRC \
    -o cve-test/test cve-test/test.c \
    $(ls $SRC/*.c | grep -vE '/(t1_(ht_)?generate_luts|bench_dwt|test_sparse_array|[a-z]+_manager)\.c$') -lm
(cd cve-test && ASAN_OPTIONS=detect_leaks=0 ./test)

make DESTDIR="$OUTPUT_DIR" install
