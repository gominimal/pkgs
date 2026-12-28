#!/bin/sh
set -e

# Security backport (see build.ncl). `set -e` plus patch's non-zero exit on a
# rejected hunk means a stale patch ABORTS the build rather than silently
# shipping an unpatched libasound.
patch -Np1 -i "CVE-2026-90781-numid.patch"   # control/ctlparse.c  numid= one-byte stack overrun (1e27d63e)
patch -Np1 -i "CVE-2026-90781.patch"         # control/ctlparse.c  name= one-byte stack overruns (f84cd4ce)
patch -Np1 -i "CVE-2026-96674.patch"         # topology/ctl.c      32-bit size overflow (f8253a68)
patch -Np1 -i "CVE-2026-96675.patch"         # pcm/pcm_multi.c     check binding indices (81c4a89e)
patch -Np1 -i "CVE-2026-96675-sparse.patch"  # pcm/pcm_multi.c     accept unbound channels (edffc5f7)
patch -Np1 -i "CVE-2026-96675-chmap.patch"   # pcm/pcm_multi.c     unbound channels in chmaps (36c34b26)

case $(uname -m) in
  x86_64)  MARCH="-march=x86-64-v3" ;;
  aarch64) MARCH="-march=armv8-a" ;;
  *)       MARCH="" ;;
esac
export CFLAGS="$MARCH -O3 -pipe -gno-record-gcc-switches -ffile-prefix-map=$(pwd)=/builddir"
export LDFLAGS="-Wl,--build-id=none"
export CXXFLAGS="${CFLAGS}"

./configure --prefix=/usr

make -j$(nproc)
make check

# Regression test for CVE-2026-90781. The overrun is a single '\0' written one
# byte past a stack array, which corrupts nothing observable on its own, so the
# test compiles ctlparse.c itself under AddressSanitizer (the copy inside
# libasound.so is not instrumented) and parses element ids that hit each of
# the three copy loops with 100 characters: a quoted name, an unquoted name,
# and a numid. Unpatched, ASan reports stack-buffer-overflow and the build
# fails; patched, each copy stops in bounds. Built in a scratch dir, never
# installed.
mkdir -p cve-test
cat > cve-test/ctlparse_overrun.c <<'EOF'
#include "../src/control/ctlparse.c"
#include <stdio.h>
#include <string.h>

static int parse(const char *s)
{
	snd_ctl_elem_id_t *id;
	snd_ctl_elem_id_alloca(&id);
	int err = snd_ctl_ascii_elem_id_parse(id, s);
	printf("parse(%zu chars) = %d, name length %zu\n",
	       strlen(s), err, strlen(snd_ctl_elem_id_get_name(id)));
	return err;
}

int main(void)
{
	char quoted[128] = "name='", unquoted[128] = "name=", numid[128] = "numid=";
	memset(quoted + 6, 'A', 100);
	strcpy(quoted + 106, "'");
	memset(unquoted + 5, 'B', 100);
	unquoted[105] = '\0';
	memset(numid + 6, '1', 100);
	numid[106] = '\0';
	if (parse(quoted) < 0 || parse(unquoted) < 0)
		return 1;
	/* A 100-digit numid is out of range, so the parse is rejected. What
	 * matters is that the copy into buf stayed in bounds getting there. */
	if (parse(numid) >= 0)
		return 1;
	return 0;
}
EOF
gcc -O1 -g -fsanitize=address -fno-omit-frame-pointer \
    -I include -I src/control \
    -o cve-test/ctlparse_overrun cve-test/ctlparse_overrun.c \
    -L src/.libs -lasound
ASAN_OPTIONS=detect_leaks=0:abort_on_error=0 \
  LD_LIBRARY_PATH="$(pwd)/src/.libs" ./cve-test/ctlparse_overrun

# Regression test for CVE-2026-96674. A mixer whose size + private size wraps
# around 32 bits must be refused with -EINVAL; unpatched, the decoder accepts
# the wrapped size and copies ~4 GB out of a small buffer. The same mixer with
# honest sizes must decode, so the refusal is about the sizes.
cat > cve-test/topology_overflow.c <<'EOF'
#include <errno.h>
#include <stdint.h>
#include <stdio.h>
#include <string.h>
#include <alsa/asoundlib.h>
#include <alsa/topology.h>
/* <sound/asound.h> clashes with <alsa/asoundlib.h>; asoc.h needs only these. */
#define SNDRV_CTL_ELEM_ID_NAME_MAXLEN 44
#define SNDRV_CTL_ELEM_ACCESS_READWRITE 3
#include <sound/uapi/asoc.h>

static struct {
	struct snd_soc_tplg_hdr mh;
	struct snd_soc_tplg_manifest m;
	struct snd_soc_tplg_hdr ch;
	struct snd_soc_tplg_mixer_control c;
} __attribute__((packed)) f;

static void header(struct snd_soc_tplg_hdr *h, uint32_t type, uint32_t payload)
{
	h->magic = SND_SOC_TPLG_MAGIC;
	h->abi = SND_SOC_TPLG_ABI_VERSION;
	h->type = type;
	h->size = sizeof(*h);
	h->payload_size = payload;
	h->count = 1;
}

static int decode(uint32_t size, uint32_t priv)
{
	snd_tplg_t *tplg = snd_tplg_new();
	memset(&f, 0, sizeof(f));
	header(&f.mh, SND_SOC_TPLG_TYPE_MANIFEST, sizeof(f.m));
	f.m.size = sizeof(f.m);
	header(&f.ch, SND_SOC_TPLG_TYPE_MIXER, sizeof(f.c));
	f.c.hdr.size = sizeof(f.c.hdr);
	f.c.hdr.type = SND_SOC_TPLG_TYPE_MIXER;
	strcpy(f.c.hdr.name, "Test Volume");
	f.c.hdr.access = SNDRV_CTL_ELEM_ACCESS_READWRITE;
	f.c.max = 1;
	f.c.size = size;
	f.c.priv.size = priv;
	int err = snd_tplg_decode(tplg, &f, sizeof(f), 0);
	snd_tplg_free(tplg);
	printf("topology decode(size %u, priv %u) = %d\n", size, priv, err);
	return err;
}

int main(void)
{
	setvbuf(stdout, NULL, _IONBF, 0);
	if (decode(sizeof(f.c), 0) != 0)
		return 1;
	return decode(sizeof(f.c) + 8, UINT32_MAX - 7) == -EINVAL ? 0 : 1;
}
EOF
gcc -O1 -I include -o cve-test/topology_overflow cve-test/topology_overflow.c \
    -L src/topology/.libs -L src/.libs -latopology -lasound
LD_LIBRARY_PATH="$(pwd)/src/topology/.libs:$(pwd)/src/.libs" ./cve-test/topology_overflow

# Regression test for CVE-2026-96675. A multi PCM that leaves channel 1 unbound
# must open; unpatched, an assertion aborts the program, and 81c4a89eb445 alone
# refuses the config. A config with every channel bound is the control.
cat > cve-test/multi_sparse.c <<'EOF'
#include <stdio.h>
#include <stdlib.h>
#include <alsa/asoundlib.h>

static int open_multi(const char *second)
{
	char text[512];
	snd_config_t *conf;
	snd_input_t *in;
	snd_pcm_t *pcm;
	int n = snprintf(text, sizeof(text),
		"pcm.t { type multi\n"
		"slaves.a { pcm { type null } channels 2 }\n"
		"bindings.0 { slave a channel 0 }\n"
		"bindings.%s { slave a channel 1 } }\n", second);
	if (snd_config_top(&conf) < 0 ||
	    snd_input_buffer_open(&in, text, n) < 0 ||
	    snd_config_load(conf, in) < 0)
		return -1;
	snd_input_close(in);
	int err = snd_pcm_open_lconf(&pcm, "t", SND_PCM_STREAM_PLAYBACK, 0, conf);
	if (err >= 0) {
		snd_pcm_free_chmaps(snd_pcm_query_chmaps(pcm));
		snd_pcm_close(pcm);
	}
	snd_config_delete(conf);
	printf("multi open(channels 0 and %s bound) = %d\n", second, err);
	return err;
}

int main(void)
{
	setvbuf(stdout, NULL, _IONBF, 0);
	return open_multi("1") == 0 && open_multi("2") == 0 ? 0 : 1;
}
EOF
gcc -O1 -I include -o cve-test/multi_sparse cve-test/multi_sparse.c -L src/.libs -lasound
LD_LIBRARY_PATH="$(pwd)/src/.libs" ./cve-test/multi_sparse

make DESTDIR=$OUTPUT_DIR install
