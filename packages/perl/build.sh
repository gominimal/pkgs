#!/bin/sh
set -e
: "${MINIMAL_ARG_VERSION:?build_args must include version}"

tar -xof "perl-${MINIMAL_ARG_VERSION}.tar.xz"
cd "perl-${MINIMAL_ARG_VERSION}"

# -F0 refuses fuzzy hunks, so a patch that no longer fits fails the build.
patch -Np1 -F0 -i ../CVE-2026-15534-1.patch   # regexec.c  cache countdown (568e6fd2)
patch -Np1 -F0 -i ../CVE-2026-15534-2.patch   # regexec.c, regexp.h  64-bit cache size (54cf3d44)
patch -Np1 -F0 -i ../CVE-2026-82560.patch     # Pod::Text  margin wider than the page (podlators 70510174)

# Upstream make -j race: Getopt::Long (2.57+, perl5#21629) does `use base`,
# but write_buildcustomize.pl only puts dist/base/lib on miniperl's bootstrap
# @INC on MSWin32. Under make -j a non-XS ext's manifypods can run before
# base.pm lands in lib/: "Can't locate base.pm in @INC ... Getopt/Long.pm"
# (pkgs#1215 arm64). Add it to the all-platform toolchain list. The check
# requires the new line directly after the anchor (the Win32 entry has the
# same indentation, so a bare grep would pass even if the sed did nothing).
# buildcustomize.pl is a build-time file only; it is not installed.
sed -i 's|^    cpan/ExtUtils-PL2Bat/lib$|&\n    dist/base/lib|' write_buildcustomize.pl
grep -A1 '^    cpan/ExtUtils-PL2Bat/lib$' write_buildcustomize.pl | grep -qx '    dist/base/lib'

export BUILD_ZLIB=False
export BUILD_BZIP2=0
case $(uname -m) in
  x86_64)  MARCH="-march=x86-64-v3" ;;
  aarch64) MARCH="-march=armv8-a" ;;
  *)       MARCH="" ;;
esac
export CFLAGS="$MARCH -O2 -pipe -gno-record-gcc-switches -ffile-prefix-map=$(pwd)=/builddir"
export LDFLAGS="-Wl,--build-id=none"
export CXXFLAGS="${CFLAGS}"

# Perl's Configure recomputes cf_time from `date` UNCONDITIONALLY, so a
# `-D cf_time=` override does NOT stick — the wall-clock still leaks into cf_time,
# which feeds $config_tag1 (perlbug/perlthanks) and the "Configuration time" line
# in Config_heavy.pl. config.over is sourced AFTER all of Configure's computation
# (perl's documented override hook), so pin cf_time/cf_by there instead.
# The sandbox already exports SOURCE_DATE_EPOCH — read it (with a fallback), don't re-set it.
CF_TIME="$(LC_ALL=C TZ=UTC date -u -d "@${SOURCE_DATE_EPOCH:-0}" 2>/dev/null || echo 'Thu Jan  1 00:00:00 UTC 1970')"
# Configure also bakes the build host's nodename (in the sandbox a per-build
# `minimal-<pid>` hostname) into several Config fields: myuname (the "Target
# system" line, via `uname -a`), myhostname, mydomain (the build machine's DNS
# domain), and the derived cf_email/perladmin.
# config.over is sourced after all computation, so pin every host-derived field
# here. myuname and osvers must carry NO kernel information: the builders'
# kernel moved 7.0.0-1013-gcp -> 1014-gcp between two world rebuilds (2026-10-10
# and 10-11) and Config.pm, Config_heavy.pl ("Target system") and Errno.pm
# (archname-osvers check) changed with it. Only the arch is real.
MYUNAME="linux builder 0.0.0 #1 smp $(uname -m) gnulinux"
cat > config.over <<EOF
cf_time='$CF_TIME'
cf_by='builder'
myuname='$MYUNAME'
osvers='0.0.0'
myhostname='builder'
mydomain=''
cf_email='build@builder'
perladmin='build@builder'
EOF

# @INC directories are keyed by the major.minor series (5.44.0 -> 5.44).
PERL_API="${MINIMAL_ARG_VERSION%.*}"

sh Configure  -des                                              \
             -D cc=gcc                                          \
             -D prefix=/usr                                     \
             -D vendorprefix=/usr                               \
             -D privlib=/usr/lib/perl5/$PERL_API/core_perl      \
             -D archlib=/usr/lib/perl5/$PERL_API/core_perl      \
             -D sitelib=/usr/lib/perl5/$PERL_API/site_perl      \
             -D sitearch=/usr/lib/perl5/$PERL_API/site_perl     \
             -D vendorlib=/usr/lib/perl5/$PERL_API/vendor_perl  \
             -D vendorarch=/usr/lib/perl5/$PERL_API/vendor_perl \
             -D man1dir=/usr/share/man/man1                     \
             -D man3dir=/usr/share/man/man3                     \
             -D pager="/usr/bin/less -isR"                      \
             -D useshrplib                                      \
             -D usethreads

make -j$(nproc)
# TEST_JOBS=$(nproc) make test_harness # TODO there are failures

# Regression test for CVE-2026-82560: an indent equal to the page width, and one
# past it, in Pod::Text and its subclasses. Unpatched, wrap() never returns when
# they are equal, and its output grows until the memory limit or the timeout
# stops it. CVE-2026-15534 has no test
# here, as upstream: it needs a string of over 128 MB.
cat > cve-pod.pl <<'EOF'
use strict;
use warnings;
for my $class (qw(Pod::Text Pod::Text::Color Pod::Text::Overstrike Pod::Text::Termcap)) {
    eval "require $class" or die $@;
    # The default indent is 4, so two levels of 36 make a margin of 76.
    for my $over (36, 40) {
        my $pod = "=pod\n\n" . ("=over $over\n\n" x 2) . "some words to wrap " x 10
            . "\n\n" . ("=back\n\n" x 2);
        my $out = '';
        my $parser = $class->new(width => 76, errors => 'none');
        $parser->output_string(\$out);
        $parser->parse_string_document($pod);
        $out =~ /some words/ or die "$class: no text in the output\n";
        print "$class, margin ", 4 + 2 * $over, ": ", length $out, " bytes\n";
    }
}
EOF
(ulimit -v 4000000; TERM=dumb LD_LIBRARY_PATH="$(pwd)" timeout 60 ./perl -Ilib cve-pod.pl)
make DESTDIR=$OUTPUT_DIR install-strip
