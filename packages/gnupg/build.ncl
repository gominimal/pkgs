# Imported from Wolfi `gnupg` by `pkgmgr import wolfi` (autotools build).
# TODO: REVIEWER — verify deps/outputs/runtime_deps + the build.sh opts.
let { Attrs, BuildSpec, Local, OutputData, Source, Test, .. } = import "minimal.ncl" in
let base-build = import "../base-build/build.ncl" in
let bash-bootstrap = import "../bash-bootstrap/build.ncl" in
let coreutils = import "../coreutils/build.ncl" in
let grep = import "../grep/build.ncl" in
let autoconf = import "../autoconf/build.ncl" in
let automake = import "../automake/build.ncl" in
let libtool = import "../libtool/build.ncl" in
let m4 = import "../m4/build.ncl" in
let make = import "../make/build.ncl" in
let pkgconf = import "../pkgconf/build.ncl" in
let toolchain = import "../toolchain/build.ncl" in
let glibc = import "../glibc/build.ncl" in
let gnutls = import "../gnutls/build.ncl" in
let sqlite = import "../sqlite/build.ncl" in
let libusb = import "../libusb/build.ncl" in
let npth = import "../npth/build.ncl" in
let libksba = import "../libksba/build.ncl" in
let libassuan = import "../libassuan/build.ncl" in
let libgcrypt = import "../libgcrypt/build.ncl" in
let libgpg-error = import "../libgpg-error/build.ncl" in
let bash = import "../bash/build.ncl" in
let bzip2 = import "../bzip2/build.ncl" in
let gettext = import "../gettext/build.ncl" in
let readline = import "../readline/build.ncl" in
let zlib = import "../zlib/build.ncl" in
let patch = import "../patch/build.ncl" in
# SOURCE: upstream's official release tarball (gnupg.org), mirrored to gs://,
# NOT the GitHub auto-generated archive. Still a full source build — we compile
# every line of C — but the release tarball is `make dist` output, so it also
# carries what upstream generated at release time: the bootstrapped `configure`,
# the pre-built .info, and the four doc diagrams.
#
# That last part is why this matters. doc/Makefile.am renders
# gnupg-module-overview.{png,pdf} and gnupg-card-architecture.{png,pdf} from SVG
# with ImageMagick's `convert`, which we do not package. They are BUILT_SOURCES,
# so make dies Error 127 before anything else, and gnupg's only doc control is
# AM_CONDITIONAL(BUILD_DOC) — all-or-nothing, so --disable-doc would also throw
# away the man pages. The release tarball ships all four already rendered, so
# the rule never fires and we keep the complete docs.
#
# It is also better provenance: gnupg.org publishes a detached PGP signature
# (gnupg-2.5.25.tar.bz2.sig) alongside it, while GitHub's archive/refs/tags
# tarballs are generated on demand, unsigned, and have changed compression in
# the past — silently changing the sha256 for an unchanged tag.
let version = "2.5.25" in
{
  name = "gnupg",
  build_deps = [
    { file = "build.sh" } | Local,
    { file = "0010-avoid-beta-warning.patch" } | Local,
    { file = "0210-dirmngr-hkp-avoid-potential-race-condition-when-some-host-die.patch" } | Local,
    { file = "fix-i18n.patch" } | Local,
    { file = "make-aes-default-for-fips.patch" } | Local,
    base-build,
    autoconf,
    automake,
    libtool,
    m4,
    make,
    pkgconf,
    # autoreconf runs autopoint: configure.ac calls AM_GNU_GETTEXT. This used to
    # arrive only through libgpg-error's and npth's runtime_deps.
    gettext,
    toolchain,
    glibc,
    # gnupg's five-library stack, all packaged alongside it in this bundle.
    libgpg-error,
    libgcrypt,
    libassuan,
    libksba,
    npth,
    # libusb is REQUIRED, not optional: configure aborts with "You need libusb
    # to build the internal ccid driver" (the smartcard reader path).
    # gnutls is what makes dirmngr exist. Without it configure prints
    # "*** Neither NTBTLS nor GNUTLS available - not building dirmngr" and
    # continues happily — so you get a gnupg with no keyserver access, no CRL
    # and no OCSP, and the only symptom is `dirmngr: command not found` much
    # later. We ship gnutls; there is no reason to lose dirmngr.
    gnutls,
    libusb,
    # sqlite is optional but load-bearing — without it configure quietly
    # continues and prints "Building without SQLite support - TOFU and Keyboxd
    # disabled", i.e. you get a gnupg missing trust-on-first-use and the
    # keybox daemon, with no build failure to tell you.
    sqlite,
    patch,
    {
      url = "gs://minimal-staging-archives/gnupg-%{version}.tar.bz2",
      sha256 = "cb92f9dd4815d2206682a0eb93e9dec884cf9bcead374ae6a7ca91df9f250091",
      extract = true,
      strip_prefix = "gnupg-%{version}",
    } | Source,
  ],
  cmd = "./build.sh",
  outputs = {
    # Discovery catch-all — rerun with `--from-build <artifact>` to refine
    # into precise, typed outputs (bins/libs/includes/…).
    everything = { glob = "usr/**", allow_executable = true } | OutputData,
  },
  # TODO: REVIEWER — trim to the shared libraries the binary actually links (ldd the build).
  runtime_deps = [
    glibc,
    # gnupg dlinks all of these; declaring only glibc meant gpg died at
    # startup with "libsqlite3.so: cannot open shared object file".
    libgpg-error,
    libgcrypt,
    libassuan,
    libksba,
    npth,
    libusb,
    sqlite,
    gnutls,
    # Read from the built binaries' DT_NEEDED: gpg, gpgv and gpgsplit link
    # libz.so.1 and libbz2.so.1.0; gpg, gpgsm, gpg-card, gpg-connect-agent and
    # gpgscm link libreadline.so.8 (which used to arrive only through
    # libassuan's runtime_deps).
    bzip2,
    readline,
    zlib,
    # addgnupghome, applygnupgdefaults, gpg-authcode-sign.sh and the libexec
    # gpg-wks-client wrapper are /bin/sh scripts using cp, mkdir, mktemp, rm
    # and cat. Both used to arrive only through the libraries' autotools
    # runtime_deps.
    bash,
    coreutils,
  ],
  attrs =
    {
      upstream_version = version,
      # Kept as GithubRepo after checking the corpus rather than taking the
      # review comment at face value. GnuProject renders `pkg:generic/gnu/gnupg`,
      # which matches ZERO advisories here; `pkg:github/gpg/gnupg` matches 1.
      # Switching would have been strictly worse.
      #
      # ⚠ Neither is where the advisories actually live: 305 gnupg advisories are
      # keyed by the NVD CPE `gnupg:gnupg`, and no provenance category reaches a
      # CPE. That needs a curated entry in package_cpe_identity.toml — the same
      # gap that made openssl read 0/0/0 while carrying 1 Critical / 5 High
      # (pkgmgr-rs#441, and the NVD-only false-negative class).
      source_provenance = { category = 'GithubRepo, owner = "gpg", repo = "gnupg" },
      # What the installed tree is built from (README "License", COPYING.other,
      # per-file SPDX tags): GPL-3.0-or-later for gnupg itself; common/ files are
      # LGPL-3.0-or-later OR GPL-2.0-or-later; mime-maker + tlv-* (gpg-wks-*,
      # gpg-mail-tube, gpg-pair-tool) LGPL-2.1-or-later; dirmngr/dns.c MIT;
      # regexp/jimregexp.c Spencer-86 (linked into gpg); gpgscm (installed,
      # tests are on) TinySCHEME BSD-3-Clause; the mail-tube / wks-utils help
      # files under share/gnupg CC0-1.0. All "-or-later" per the file headers.
      license_spdx = "GPL-3.0-or-later AND (LGPL-3.0-or-later OR GPL-2.0-or-later) AND LGPL-2.1-or-later AND MIT AND BSD-3-Clause AND Spencer-86 AND CC0-1.0",
    } | Attrs,
  tests = {
    smoke =
      {
        class = 'Standalone,
        test_deps = [bash-bootstrap, coreutils, grep],
        cmds = [
          # TODO: REVIEWER — ported from the Wolfi test block; verify each
          # against minimal's toolchain (bins on PATH, flags supported).
          ["/bin/bash", "-c", "gpg --version"],
          ["/bin/bash", "-c", "gpg --help"],
          ["/bin/bash", "-c", "export GNUPGHOME=$(mktemp -d)\n\n# Generate a test keypair in batch mode (no passphrase, no pinentry needed)\ngpg --batch --pinentry-mode loopback --passphrase \"\" \\\n  --quick-gen-key \"Test User <test@example.com>\" rsa2048 sign 0\n\n# Verify the key was created and is listed\ngpg --list-keys | grep -F \"Test User\"\ngpg --list-keys | grep -F \"test@example.com\""],
          ["/bin/bash", "-c", "export GNUPGHOME=$(mktemp -d)\n\n# Generate a key for encryption/decryption test\ngpg --batch --pinentry-mode loopback --passphrase \"\" \\\n  --quick-gen-key \"Enc User <enc@example.com>\" rsa2048 encr 0\n\n# Encrypt a message to the key\necho \"gnupg encryption test payload\" | \\\n  gpg --batch --yes --trust-model always \\\n  --encrypt --recipient \"enc@example.com\" \\\n  --output /tmp/test-encrypted.gpg\n\n# Decrypt and verify the original plaintext is recovered\ngpg --batch --pinentry-mode loopback --passphrase \"\" \\\n  --decrypt /tmp/test-encrypted.gpg | grep -F \"gnupg encryption test payload\""],
          ["/bin/bash", "-c", "export GNUPGHOME=$(mktemp -d)\n\n# Generate a key for signing test\ngpg --batch --pinentry-mode loopback --passphrase \"\" \\\n  --quick-gen-key \"Sign User <sign@example.com>\" rsa2048 sign 0\n\n# Create a test file and sign it\necho \"gnupg signature test payload\" > /tmp/test-sign.txt\ngpg --batch --pinentry-mode loopback --passphrase \"\" \\\n  --detach-sign --output /tmp/test-sign.txt.sig /tmp/test-sign.txt\n\n# Verify the signature\ngpg --verify /tmp/test-sign.txt.sig /tmp/test-sign.txt"],
          ["/bin/bash", "-c", "dirmngr --version"],
          ["/bin/bash", "-c", "dirmngr-client --version"],
          ["/bin/bash", "-c", "gpgconf --version"],
          ["/bin/bash", "-c", "gpg-connect-agent --help"],
          ["/bin/bash", "-c", "gpg --version"],
          ["/bin/bash", "-c", "gpg --help"],
          ["/bin/bash", "-c", "gpg --list-keys"],
          ["/bin/bash", "-c", "gpg-agent --version"],
          ["/bin/bash", "-c", "gpg-agent --help"],
          ["/bin/bash", "-c", "gpg-wks-server --version"],
          ["/bin/bash", "-c", "gpg-wks-server --help"],
          ["/bin/bash", "-c", "gpgsm --version"],
          ["/bin/bash", "-c", "gpgsm --help"],
          ["/bin/bash", "-c", "gpgv --version"],
          ["/bin/bash", "-c", "gpgv --help"],
          ["/bin/bash", "-c", "gpgsplit --version"],
          ["/bin/bash", "-c", "gpgparsemail --help"],
        ],
      } | Test,
  },
} | BuildSpec
