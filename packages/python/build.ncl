let { subsetOf, Attrs, BuildSpec, Local, OutputBin, OutputData, OutputLib, Source, Test, .. } = import "minimal.ncl" in
let gcc-runtime = import "../gcc-runtime/build.ncl" in
let base-build = import "../base-build/build.ncl" in
let bash-bootstrap = import "../bash-bootstrap/build.ncl" in
let coreutils = import "../coreutils/build.ncl" in
let grep = import "../grep/build.ncl" in
let tzdata = import "../tzdata/build.ncl" in
let bzip2 = import "../bzip2/build.ncl" in
let make = import "../make/build.ncl" in
let gdbm = import "../gdbm/build.ncl" in
let ncurses = import "../ncurses/build.ncl" in
let pkgconf = import "../pkgconf/build.ncl" in
let sqlite = import "../sqlite/build.ncl" in
let toolchain = import "../toolchain/build.ncl" in
let util-linux = import "../util-linux/build.ncl" in

let bash = import "../bash/build.ncl" in
let libffi = import "../libffi/build.ncl" in
let libmpdec = import "../libmpdec/build.ncl" in
let expat = import "../expat/build.ncl" in
let openssl = import "../openssl/build.ncl" in
let glibc = import "../glibc/build.ncl" in
let zlib = import "../zlib/build.ncl" in
let xz = import "../xz/build.ncl" in
let zstd = import "../zstd/build.ncl" in

let version = "3.15.3" in
{
  name = "python",
  build_deps = [
    { file = "build.sh" } | Local,
    {
      url = "gs://minimal-staging-archives/Python-%{version}.tar.xz",
      sha256 = "56662f9aa410e0477977b21dcda5f81884e5e0083c915e7259d2f4ccde4fb1a8"
    } | Source,
    base-build,
    make,
    gdbm,
    ncurses,
    pkgconf,
    sqlite,
    toolchain,
    util-linux,
  ],
  runtime_deps = [
    # glibc dlopens libgcc_s.so.1 to unwind on pthread_exit and aborts without it.
    # A dlopen is not DT_NEEDED, so missing-runtime_deps can't see it. glibc builds
    # with python-bootstrap, so this package is outside gcc's build graph and
    # gcc_runtime_guard rule 4 allows the edge.
    subsetOf gcc-runtime ["libgcc"],
    bash,
    libffi,
    libmpdec, # _decimal links libmpdec
    expat,
    openssl,
    glibc,
    zlib,
    bzip2, # _bz2 links libbz2
    subsetOf util-linux ["libuuid"],
    xz,
    zstd, # _zstd (compression.zstd) and _remote_debugging NEED libzstd.so.1
  ],

  cmd = "./build.sh",
  build_args = {
    include version,
  },
  outputs = {
    # Wildcards avoid coupling to a specific python minor version: the
    # `python3.*` patterns match whichever minor is installed.
    python3 = { glob = "usr/bin/python3" } | OutputBin,
    python3_minor = { glob = "usr/bin/python3.*" } | OutputBin,
    pip3 = { glob = "usr/bin/pip3" } | OutputBin,
    pip3_minor = { glob = "usr/bin/pip3.*" } | OutputBin,
    pydoc3 = { glob = "usr/bin/pydoc3" } | OutputBin,
    pydoc3_minor = { glob = "usr/bin/pydoc3.*" } | OutputBin,
    python3-config = { glob = "usr/bin/python3-config" } | OutputBin,
    python3_minor-config = { glob = "usr/bin/python3.*-config" } | OutputBin,

    libs = { glob = "usr/lib/libpython*.so*" } | OutputLib,
    datas = { glob = "usr/lib/python*/**", allow_executable = true } | OutputData,

    includes = { glob = "usr/include/python*/**" } | OutputData,
    pkgconfigs = { glob = "usr/lib/pkgconfig/*.pc" } | OutputData,
  },

  attrs =
    {
      upstream_version = version,
      license_spdx = "Python-2.0.1",
      source_provenance = {
        category = 'GithubRepo,
        owner = "python",
        repo = "cpython",
      },
    } | Attrs,

  tests = {
    smoketest_output =
      {
        class = 'Standalone,
        test_deps = [bash-bootstrap, grep],
        cmds = [
          ["/bin/bash", "-c", "echo 'print(\"Hello Python\")' > script.py"],
          ["/bin/python3", "script.py"],
          ["/bin/bash", "-c", "python3 script.py > output.txt"],
          ["/bin/bash", "-c", "grep -q '^Hello Python$' output.txt"],
        ],
      } | Test,

    # build.sh strips debug info from libpython and the lib-dynload extension
    # modules. Load the stripped modules and use them: a compress/decompress
    # round trip each, a hash, a TLS context and a C call through ctypes.
    stripped_extensions_work =
      {
        class = 'Standalone,
        test_deps = [bash-bootstrap, coreutils],
        cmds = [
          [
            "/bin/bash",
            "-c",
            m%"
              cat > poc.py <<'PYEOF'
              import bz2, ctypes, hashlib, lzma, ssl, sys, zlib

              data = b'minimal ' * 1000
              failures = []
              for name, mod in (('bz2', bz2), ('lzma', lzma), ('zlib', zlib)):
                  if mod.decompress(mod.compress(data)) != data:
                      failures.append(name + ' round trip changed the data')
              if hashlib.sha256(b'abc').hexdigest() != 'ba7816bf8f01cfea414140de5dae2223b00361a396177a9cb410ff61f20015ad':
                  failures.append('sha256(abc) is wrong')
              ssl.create_default_context()
              if ctypes.CDLL(None).abs(-7) != 7:
                  failures.append('ctypes call into libc returned the wrong value')

              for f in failures:
                  print('FAIL: ' + f, file=sys.stderr)
              sys.exit(1 if failures else 0)
              PYEOF
              python3 poc.py
            "%
          ],
        ],
      } | Test,

    # decimal is the C extension (_decimal on libmpdec), not the pure-Python
    # _pydecimal it silently falls back to when _decimal does not import. The
    # fallback gives the same answers, only far slower, so check which
    # implementation is loaded and then that it computes.
    decimal_uses_libmpdec =
      {
        class = 'Standalone,
        test_deps = [bash-bootstrap, coreutils],
        cmds = [
          [
            "/bin/bash",
            "-c",
            m%"
              cat > poc.py <<'PYEOF'
              import sys
              import _decimal
              import decimal

              failures = []
              if decimal.Decimal is not _decimal.Decimal:
                  failures.append('decimal.Decimal is not the C type')
              if '_pydecimal' in sys.modules:
                  failures.append('decimal loaded the pure-Python _pydecimal')
              if decimal.__libmpdec_version__ != _decimal.__libmpdec_version__:
                  failures.append('decimal does not report the linked libmpdec version')

              decimal.getcontext().prec = 50
              got = str(decimal.Decimal(2).sqrt())
              if got != '1.4142135623730950488016887242096980785696718753769':
                  failures.append('sqrt(2) to 50 digits is wrong: ' + got)
              if decimal.Decimal('0.1') + decimal.Decimal('0.2') != decimal.Decimal('0.3'):
                  failures.append('0.1 + 0.2 != 0.3')

              for f in failures:
                  print('FAIL: ' + f, file=sys.stderr)
              sys.exit(1 if failures else 0)
              PYEOF
              python3 poc.py
            "%
          ],
        ],
      } | Test,

    # zoneinfo resolves IANA zone names from the system tz database
    # (/usr/share/zoneinfo, from the tzdata package)
    smoketest_zoneinfo =
      {
        class = 'Standalone,
        test_deps = [tzdata],
        cmds = [
          ["/bin/python3", "-c", "import zoneinfo; zoneinfo.ZoneInfo('Europe/Paris')"],
        ],
      } | Test,

    smoketest_math =
      {
        class = 'Standalone,
        test_deps = [bash-bootstrap, grep],
        cmds = [
          ["/bin/bash", "-c", "echo 'print(2 + 2)' > math.py"],
          ["/bin/bash", "-c", "python3 math.py | grep -q '^4$'"],
          ["/bin/bash", "-c", "echo 'print(10 * 5)' > multiply.py"],
          ["/bin/bash", "-c", "python3 multiply.py | grep -q '^50$'"],
        ],
      } | Test,

    smoketest_imports =
      {
        class = 'Standalone,
        test_deps = [bash-bootstrap, coreutils, grep],
        cmds = [
          ["/bin/bash", "-c", "cat > mymodule.py << 'EOF'\ndef greet(name):\n    return f\"Hello, {name}\"\nEOF"],
          ["/bin/bash", "-c", "cat > use_module.py << 'EOF'\nimport mymodule\nprint(mymodule.greet(\"World\"))\nEOF"],
          ["/bin/bash", "-c", "python3 use_module.py | grep -q '^Hello, World$'"],
        ],
      } | Test,

    # CVE-2026-19672 regression: fails without the gh-155999 fix.
    #
    # The member name leaves the destination and comes back. The resolved path
    # lands inside, so the containment check passes and the FILE is extracted
    # correctly -- that part is true both before and after the fix. What the
    # fix changes is that the intermediate `escaped.evil` directory is no
    # longer created outside the destination on the way there.
    tarfile_filter_stays_in_destination =
      {
        class = 'Standalone,
        test_deps = [bash-bootstrap, coreutils],
        cmds = [
          [
            "/bin/bash",
            "-c",
            m%"
              cat > poc.py <<'PYEOF'
              import io, os, sys, tarfile, tempfile

              work = tempfile.mkdtemp()
              dest = os.path.join(work, 'dest')
              os.makedirs(dest)
              outside = os.path.join(work, 'escaped.evil')

              buf = io.BytesIO()
              with tarfile.open(fileobj=buf, mode='w') as tf:
                  payload = b'content'
                  ti = tarfile.TarInfo('../escaped.evil/../dest/sub/file')
                  ti.size = len(payload)
                  tf.addfile(ti, io.BytesIO(payload))
              buf.seek(0)

              with tarfile.open(fileobj=buf, mode='r') as tf:
                  tf.extractall(dest, filter='data')

              failures = []
              if os.path.isdir(outside):
                  failures.append('directory created OUTSIDE destination: ' + outside)
              if not os.path.isfile(os.path.join(dest, 'sub', 'file')):
                  failures.append('expected file missing at dest/sub/file')

              for f in failures:
                  print('FAIL: ' + f)
              sys.exit(1 if failures else 0)
              PYEOF
              python3 poc.py
            "%
          ],
        ],
      } | Test,

    # CVE-2026-87910 regression: fails without the gh-157265 fix.
    #
    # `q` is a hard link to the symlink `a/b/s -> ../escape`. `a/b/s` itself
    # is fine (it resolves inside the destination), so linking fails over to
    # extracting a copy as `q`, where `../escape` DOES leave the destination.
    # The filter rejects that by returning None; unpatched tarfile ignores
    # the None and creates `q -> ../escape` anyway.
    tarfile_link_fallback_honors_filter_none =
      {
        class = 'Standalone,
        test_deps = [bash-bootstrap, coreutils],
        cmds = [
          [
            "/bin/bash",
            "-c",
            m%"
              cat > poc.py <<'PYEOF'
              import io, os, sys, tarfile, tempfile

              work = tempfile.mkdtemp()
              dest = os.path.join(work, 'dest')
              os.makedirs(dest)

              buf = io.BytesIO()
              with tarfile.open(fileobj=buf, mode='w') as tf:
                  s = tarfile.TarInfo('a/b/s')
                  s.type = tarfile.SYMTYPE
                  s.linkname = '../escape'
                  tf.addfile(s)
                  q = tarfile.TarInfo('q')
                  q.type = tarfile.LNKTYPE
                  q.linkname = 'a/b/s'
                  tf.addfile(q)
              buf.seek(0)

              def skip_unsafe(member, path):
                  try:
                      return tarfile.data_filter(member, path)
                  except tarfile.FilterError:
                      return None

              with tarfile.open(fileobj=buf, mode='r') as tf:
                  tf.extractall(dest, filter=skip_unsafe)

              failures = []
              if os.path.lexists(os.path.join(dest, 'q')):
                  failures.append('rejected link fallback extracted anyway as dest/q')
              if os.readlink(os.path.join(dest, 'a', 'b', 's')) != '../escape':
                  failures.append('expected dest/a/b/s -> ../escape')

              for f in failures:
                  print('FAIL: ' + f)
              sys.exit(1 if failures else 0)
              PYEOF
              python3 poc.py
            "%
          ],
        ],
      } | Test,

    # CVE-2026-111943 regression: fails on a bundled pip older than 26.2.2, whose
    # vendored certifi trusts emSign ECC Root CA - G3. Checks the version floor,
    # and the root by its SHA-256 fingerprint, in both the pip the interpreter
    # ships in site-packages and the wheel ensurepip would install from. No
    # network.
    pip_certifi_distrusts_emsign_ecc_g3 =
      {
        class = 'Standalone,
        test_deps = [bash-bootstrap, coreutils],
        cmds = [
          [
            "/bin/bash",
            "-c",
            m%"
              cat > poc.py <<'PYEOF'
              import hashlib, re, ssl, sys, zipfile
              import ensurepip, pip
              from pip._vendor import certifi

              G3 = '86a1ecba089c4a8d3bbe2734c612ba341d813e043cf9e8a862cd5c57a36bbe6b'

              def fingerprints(pem):
                  return {hashlib.sha256(ssl.PEM_cert_to_DER_cert(c)).hexdigest()
                          for c in re.findall(r'-----BEGIN CERTIFICATE-----.*?-----END CERTIFICATE-----',
                                              pem, re.S)}

              def ver(v):
                  return tuple(int(x) for x in re.match(r'\d+(?:\.\d+)*', v).group().split('.'))

              failures = []
              if ver(pip.__version__) < (26, 2, 2):
                  failures.append('site-packages pip is %s, want >= 26.2.2' % pip.__version__)
              if ver(ensurepip.version()) < (26, 2, 2):
                  failures.append('ensurepip bundles pip %s, want >= 26.2.2' % ensurepip.version())

              installed = fingerprints(open(certifi.where()).read())
              if len(installed) < 100:
                  failures.append('pip certifi bundle has only %d roots' % len(installed))
              if G3 in installed:
                  failures.append('site-packages pip certifi trusts emSign ECC Root CA - G3')

              with ensurepip._get_pip_whl_path_ctx() as whl:
                  with zipfile.ZipFile(whl) as z:
                      bundled = fingerprints(z.read('pip/_vendor/certifi/cacert.pem').decode())
              if G3 in bundled:
                  failures.append('ensurepip wheel certifi trusts emSign ECC Root CA - G3')

              for f in failures:
                  print('FAIL: ' + f, file=sys.stderr)
              sys.exit(1 if failures else 0)
              PYEOF
              python3 poc.py
            "%
          ],
        ],
      } | Test,

    # CVE-2025-15367 regression: fails without the gh-143923 fix, where poplib
    # sends a command containing CR/LF verbatim, so a username can smuggle in
    # extra POP3 commands. Exercises `_putcmd` directly -- no network.
    poplib_rejects_control_characters =
      {
        class = 'Standalone,
        test_deps = [bash-bootstrap, coreutils],
        cmds = [
          [
            "/bin/bash",
            "-c",
            m%"
              cat > poc.py <<'PYEOF'
              import poplib, sys

              class Fake(poplib.POP3):
                  def __init__(self):
                      self.encoding = 'UTF-8'
                      self._debugging = 0
                      self.sent = []
                  def _putline(self, line):
                      self.sent.append(line)

              failures = []
              f = Fake()
              f._putcmd('USER alice')
              if f.sent != [b'USER alice']:
                  failures.append('a normal command was not sent: %r' % (f.sent,))
              for bad in ('USER a\r\nDELE 1', 'USER a\nQUIT', 'NOOP\x00', 'USER a\x7f'):
                  try:
                      f._putcmd(bad)
                  except ValueError:
                      continue
                  failures.append('control characters were sent: %r' % (bad,))

              for m in failures:
                  print('FAIL: ' + m, file=sys.stderr)
              sys.exit(1 if failures else 0)
              PYEOF
              python3 poc.py
            "%
          ],
        ],
      } | Test,

    # CVE-2026-12345 regression (gh-157579). The race itself is not
    # reproducible deterministically, so this guards the fix's presence and its
    # normal behaviour: on Linux the fixed cleanup works relative to open
    # directory fds (`tempfile._rmtree_use_dir_fd`) and rmtree passes the fd to
    # its error hook (`_onexc_kwargs`). Neither exists without the fix.
    # Then a tree with a read-only subdirectory, which forces the
    # permission-reset path the fix rewrote, must still clean up completely.
    tempfile_cleanup_race_fix =
      {
        class = 'Standalone,
        test_deps = [bash-bootstrap, coreutils],
        cmds = [
          [
            "/bin/bash",
            "-c",
            m%"
              cat > poc.py <<'PYEOF'
              import inspect, os, shutil, stat, sys, tempfile

              failures = []
              if getattr(tempfile, '_rmtree_use_dir_fd', None) is not True:
                  failures.append('tempfile does not clean up via directory fds')
              if '_onexc_kwargs' not in inspect.signature(shutil.rmtree).parameters:
                  failures.append('shutil.rmtree lacks the gh-157579 onexc kwargs')

              d = tempfile.TemporaryDirectory()
              root = d.name
              sub = os.path.join(root, 'ro')
              os.mkdir(sub)
              with open(os.path.join(sub, 'f'), 'w') as fh:
                  fh.write('x')
              os.chmod(sub, stat.S_IRUSR | stat.S_IXUSR)
              d.cleanup()
              if os.path.exists(root):
                  failures.append('cleanup left %s behind' % root)

              for m in failures:
                  print('FAIL: ' + m, file=sys.stderr)
              sys.exit(1 if failures else 0)
              PYEOF
              python3 poc.py
            "%
          ],
        ],
      } | Test,

    # CVE-2026-15806 regression: without the gh-155694 fix the https credentials
    # come back for the http URL, and HTTPPasswordMgrWithPriorAuth pre-emptively
    # sends them.
    urllib_credentials_scoped_by_scheme =
      {
        class = 'Standalone,
        test_deps = [bash-bootstrap, coreutils],
        cmds = [
          [
            "/bin/bash",
            "-c",
            m%"
              cat > poc.py <<'PYEOF'
              import sys, urllib.request

              failures = []
              mgr = urllib.request.HTTPPasswordMgr()
              mgr.add_password('realm', 'https://example.com/', 'user', 'secret')
              got = mgr.find_user_password('realm', 'https://example.com/')
              if got != ('user', 'secret'):
                  failures.append('https credentials not found for https URL: %r' % (got,))
              got = mgr.find_user_password('realm', 'http://example.com/')
              if got != (None, None):
                  failures.append('https credentials returned for http URL: %r' % (got,))

              prior = urllib.request.HTTPPasswordMgrWithPriorAuth()
              handler = urllib.request.HTTPBasicAuthHandler(prior)
              handler.add_password(None, 'https://example.com/', 'user', 'secret',
                                   is_authenticated=True)
              req = urllib.request.Request('http://example.com/')
              handler.http_request(req)
              if req.has_header('Authorization'):
                  failures.append('pre-emptive Authorization sent to http URL: %r'
                                  % req.get_header('Authorization'))

              for f in failures:
                  print('FAIL: ' + f, file=sys.stderr)
              sys.exit(1 if failures else 0)
              PYEOF
              python3 poc.py
            "%
          ],
        ],
      } | Test,

    # CVE-2026-15310 regression: without the gh-156002 fix one read(8192) of a
    # 32 MiB all-zero LZMA or bzip2 member peaks at ~80+ MiB, because the whole
    # first compressed chunk is expanded at once. With it the peak is the decoder
    # state plus one bounded chunk.
    # Both modules are required: a missing lzma or bz2 fails the test.
    zipfile_read_bounds_decompression =
      {
        class = 'Standalone,
        test_deps = [bash-bootstrap, coreutils],
        cmds = [
          [
            "/bin/bash",
            "-c",
            m%"
              cat > poc.py <<'PYEOF'
              import io, sys, tracemalloc, zipfile

              methods = []
              for name, mod, const in (('lzma', 'lzma', zipfile.ZIP_LZMA),
                                       ('bzip2', 'bz2', zipfile.ZIP_BZIP2)):
                  try:
                      __import__(mod)
                  except ImportError:
                      print('missing: %s module does not import' % mod, file=sys.stderr)
                      continue
                  methods.append((name, const))
              for need in ('lzma', 'bzip2'):
                  if not any(n == need for n, _ in methods):
                      print('FAIL: %s module missing from the runtime closure' % need, file=sys.stderr)
                      sys.exit(1)

              SIZE = 32 * 1024 * 1024
              # liblzma's decoder state (an 8 MiB dictionary at the default preset) is
              # allocated through PyMem and so counted by tracemalloc; 16 MiB leaves room
              # for it while an unbounded read of the 32 MiB member peaks far above.
              LIMIT = 16 * 1024 * 1024
              failures = []
              for name, const in methods:
                  buf = io.BytesIO()
                  # Explicit timestamp: the test sandbox clock can read 1970,
                  # which a zip header cannot encode (DOS dates start 1980).
                  zi = zipfile.ZipInfo('big', date_time=(1980, 1, 1, 0, 0, 0))
                  zi.compress_type = const
                  with zipfile.ZipFile(buf, 'w') as zf:
                      zf.writestr(zi, b'\0' * SIZE)
                  data = buf.getvalue()
                  with zipfile.ZipFile(io.BytesIO(data)) as zf:
                      with zf.open('big') as f:
                          tracemalloc.start()
                          chunk = f.read(8192)
                          _, peak = tracemalloc.get_traced_memory()
                          tracemalloc.stop()
                  print('%s: archive %d bytes, read(8192) peak %d bytes' % (name, len(data), peak),
                    file=sys.stderr)
                  if chunk != b'\0' * 8192:
                      failures.append('%s: wrong data from read(8192)' % name)
                  if peak > LIMIT:
                      failures.append('%s: read(8192) peaked at %d bytes (> %d)' % (name, peak, LIMIT))

              for f in failures:
                  print('FAIL: ' + f, file=sys.stderr)
              sys.exit(1 if failures else 0)
              PYEOF
              python3 poc.py
            "%
          ],
        ],
      } | Test,

    # CVE-2026-17084 regression: without the gh-155292 fix these letters (uncased
    # in Unicode 3.2.0, cased in later versions) are folded by stringprep and so
    # encode to non-standard A-labels. Expected A-labels are upstream's
    # from test_codecs.test_new_unicode_case_folding.
    idna_nameprep_uses_unicode_3_2_case_folding =
      {
        class = 'Standalone,
        test_deps = [bash-bootstrap, coreutils],
        cmds = [
          [
            "/bin/bash",
            "-c",
            m%"
              cat > poc.py <<'PYEOF'
              import sys, stringprep
              from encodings import idna

              failures = []
              # Letters with no case mapping in Unicode 3.2.0 that gained one later.
              # RFC 3454 B.3 is fixed at Unicode 3.2.0, so they must map to themselves.
              for ch in ('\N{CHEROKEE LETTER A}', '\N{GEORGIAN CAPITAL LETTER AN}',
                         '\N{CYRILLIC LETTER PALOCHKA}', '\N{ROMAN NUMERAL REVERSED ONE HUNDRED}'):
                  got = stringprep.map_table_b3(ch)
                  if got != ch:
                      failures.append('map_table_b3(U+%04X) = %r, want identity' % (ord(ch), got))
              # A case mapping that DID exist in 3.2 must still apply.
              if stringprep.map_table_b3('A') != 'a':
                  failures.append('map_table_b3("A") no longer lowercases')

              cases = [
                  ('\N{CHEROKEE LETTER A}\N{CHEROKEE LETTER A}', b'xn--58da'),
                  ('\N{GEORGIAN CAPITAL LETTER AN}.', b'xn--7md.'),
                  ('\N{CYRILLIC LETTER PALOCHKA}.example', b'xn--d5a.example'),
                  ('\N{ROMAN NUMERAL REVERSED ONE HUNDRED}.example.', b'xn--q5g.example.'),
                  ('pyth\xf6n.org', b'xn--pythn-mua.org'),
              ]
              for u, want in cases:
                  got = u.encode('idna')
                  if got != want:
                      failures.append('%a.encode("idna") = %r, want %r' % (u, got, want))

              for f in failures:
                  print('FAIL: ' + f, file=sys.stderr)
              sys.exit(1 if failures else 0)
              PYEOF
              python3 poc.py
            "%
          ],
        ],
      } | Test,
  },
} | BuildSpec
