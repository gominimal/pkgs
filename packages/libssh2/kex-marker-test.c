/* A server that names only a KEX marker (ext-info-c, kex-strict-c-v00@openssh.com)
 * must fail the handshake with a key exchange error, and must get nothing from
 * the client after its KEXINIT. The control server names a real method and
 * must get the client's first key exchange message. */
#include <libssh2.h>
#include <signal.h>
#include <stdio.h>
#include <string.h>
#include <sys/socket.h>
#include <sys/wait.h>
#include <unistd.h>

static int get(int fd, void *b, size_t n)
{
  char *p = b;
  while(n) {
    ssize_t r = read(fd, p, n);
    if(r <= 0) return -1;
    p += r;
    n -= (size_t)r;
  }
  return 0;
}

/* The next unencrypted packet's message type, or 0 when the client is gone. */
static int message(int fd)
{
  static unsigned char body[65536];
  unsigned char h[4];
  if(get(fd, h, 4)) return 0;
  size_t n = (size_t)h[0] << 24 | h[1] << 16 | h[2] << 8 | h[3];
  if(n < 2 || n > sizeof(body) || get(fd, body, n)) return 0;
  return body[1];
}

static size_t name_list(unsigned char *p, const char *s)
{
  size_t n = strlen(s);
  p[0] = p[1] = p[2] = 0;
  p[3] = (unsigned char)n;
  memcpy(p + 4, s, n);
  return n + 4;
}

static int serve(int fd, const char *kex)
{
  const char *lists[10] = { kex, "ssh-ed25519,rsa-sha2-256", "aes256-ctr",
    "aes256-ctr", "hmac-sha2-256", "hmac-sha2-256", "none", "none", "", "" };
  unsigned char p[1024] = { 0 };
  size_t n = 5;
  p[n++] = 20; /* SSH_MSG_KEXINIT */
  n += 16;     /* cookie */
  for(int i = 0; i < 10; i++) n += name_list(p + n, lists[i]);
  n += 5;      /* first_kex_packet_follows, reserved */
  size_t pad = 4;
  while((n + pad) % 8) pad++;
  n += pad;
  p[2] = (unsigned char)((n - 4) >> 8);
  p[3] = (unsigned char)(n - 4);
  p[4] = (unsigned char)pad;
  const char banner[] = "SSH-2.0-test\r\n";
  if(write(fd, banner, sizeof(banner) - 1) < 0 || write(fd, p, n) < 0) return 99;
  char c = 0;
  while(c != '\n') if(get(fd, &c, 1)) return 98;
  if(message(fd) != 20) return 97;
  return message(fd);
}

static int check(const char *kex, const char *prefs, int marker)
{
  int sv[2], status = 0;
  if(socketpair(AF_UNIX, SOCK_STREAM, 0, sv)) return 1;
  pid_t pid = fork();
  if(pid < 0) return 1;
  if(!pid) {
    close(sv[0]);
    _exit(serve(sv[1], kex));
  }
  close(sv[1]);
  LIBSSH2_SESSION *s = libssh2_session_init();
  if(!s || (prefs && libssh2_session_method_pref(s, LIBSSH2_METHOD_KEX, prefs)))
    return 1;
  int rc = libssh2_session_handshake(s, sv[0]);
  close(sv[0]);
  libssh2_session_free(s);
  if(waitpid(pid, &status, 0) != pid || !WIFEXITED(status)) return 1;
  int sent = WEXITSTATUS(status);
  int ok = marker
    ? (rc == LIBSSH2_ERROR_KEX_FAILURE || rc == LIBSSH2_ERROR_KEY_EXCHANGE_FAILURE)
      && sent == 0
    : rc != 0 && sent == 30; /* SSH_MSG_KEX_ECDH_INIT */
  printf("%s kex=%s prefs=%s handshake=%d next_message=%d\n", ok ? "ok" : "FAIL",
         kex, prefs ? prefs : "default", rc, sent);
  fflush(stdout);
  return !ok;
}

int main(void)
{
  const char *real = "curve25519-sha256";
  const char *markers[] = { "ext-info-c", "kex-strict-c-v00@openssh.com" };
  int bad = 0;
  signal(SIGPIPE, SIG_IGN);
  if(libssh2_init(0)) return 1;
  for(int p = 0; p < 2; p++) {
    const char *prefs = p ? real : NULL;
    bad |= check(real, prefs, 0);
    for(int m = 0; m < 2; m++) bad |= check(markers[m], prefs, 1);
  }
  return bad;
}
