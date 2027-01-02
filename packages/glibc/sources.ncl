# glibc's version, source and patches, shared with ../glibc-i18n so the locale
# sources it ships are the ones this glibc was built from.
let { Local, Source, .. } = import "minimal.ncl" in
let version = "2.44" in
{
  include version,
  files = [
    {
      # Downloadable from: https://ftp.gnu.org/gnu/glibc/
      url = "gs://minimal-staging-archives/glibc-%{version}.tar.xz",
      sha256 = "37f600f2bef3c5e8300147059568b2a2e40a7ad6ccc65ce942556d49429cc667"
    } | Source,
    # glibc 2.44 release branch, `git diff glibc-2.44..a19add984c` of
    # sourceware release/2.44/master (2.44-95; header lists all 95 commits).
    # Fixes CVE-2026-19499 (63b53df549), CVE-2026-19542 (d6ff274313),
    # CVE-2026-77117 (6f9b2bfa50), CVE-2026-80489 (cb61572ea3),
    # CVE-2026-8674 (1f50262410), CVE-2026-18374 (0b4e41fc51 + 30950ce64d),
    # CVE-2026-86805 + CVE-2026-95818 (6b48c0b29c), CVE-2026-100290
    # (fcfb867c58), CVE-2026-115819 (063fdd4c7e), CVE-2026-121758
    # (625054f30f), CVE-2026-126765 (809fd7179d), CVE-2026-124024
    # (18d998ebe1), CVE-2026-121757 (a19add984c); also CVE-2026-84243
    # (438677ef49). Drop on the bump to 2.45.
    { file = "0001-glibc-2.44-release-branch-a19add984c.patch" } | Local,
    # CVE-2026-136270, OUTPUT_CHARSET not ignored in AT_SECURE programs
    # (GLIBC-SA-2026-0033): glibc master 360590d3b2, not yet on release/2.44.
    { file = "0002-CVE-2026-136270-intl-output-charset-at-secure.patch" } | Local,
    # CVE-2026-146838, CP1255 (and CP1258) MB_CUR_MAX of 1 lets wcrtomb and
    # wcsrtombs overflow (GLIBC-SA-2026-0036): glibc master 622b721b23, not
    # yet on release/2.44. Drop both once the 2.44 branch or 2.45 carries them.
    { file = "0003-CVE-2026-146838-cp1255-cp1258-mb-cur-max.patch" } | Local,
  ],
}
