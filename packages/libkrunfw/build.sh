#!/bin/sh
set -ex

# The Makefile fetches the guest kernel, a pre-patched libkrun/linux tree, with
#   git clone --depth 1 --branch $(KERNEL_TAG) ... $(KERNEL_SOURCES)
# The sandbox has no network, so the same tag's archive is vendored as a Source
# and the clone is replaced by unpacking it. The rest of that rule (.config,
# olddefconfig) runs unchanged. Stop if the rule changed or the vendored archive
# is not the tag the Makefile names.
tab=$(printf '\t')
clone='git clone --depth 1 --branch $(KERNEL_TAG) https://github.com/libkrun/linux.git $(KERNEL_SOURCES)'
grep -qxF "$tab$clone" Makefile && grep -qxF 'KERNEL_TAG = v$(FULL_VERSION)-$(KERNEL_VERSION)' Makefile || {
  echo "libkrunfw's Makefile fetches the kernel another way; update build.sh and build.ncl's kernel Source:" >&2
  grep -n '^KERNEL_\|git clone\|curl' Makefile >&2
  exit 1
}
full_version=$(sed -n 's/^FULL_VERSION = //p' Makefile)
kernel_version=$(sed -n 's/^KERNEL_VERSION = //p' Makefile)
kernel_tarball="v${full_version}-${kernel_version}.tar.gz"
[ -f "$kernel_tarball" ] || {
  echo "libkrunfw Makefile wants $kernel_tarball (KERNEL_VERSION=$kernel_version) but it is not vendored:" >&2
  ls -1 v*-*.tar.gz >&2 || true
  echo "bump kernel_version / the kernel Source in build.ncl" >&2
  exit 1
}
sed -i "s|^${tab}git clone .*|${tab}mkdir \$(KERNEL_SOURCES) \&\& tar -xof $kernel_tarball --strip-components=1 -C \$(KERNEL_SOURCES)|" Makefile

# Build the firmware shared object: compiles the guest kernel, then bundles the
# image into kernel.c via bin2cbundle.py (needs python + pyelftools).
#
# Run a plain in-dir `make -jN` — NOT `make -C` and NOT an exported MAKEFLAGS.
# libkrunfw forwards MAKEFLAGS verbatim into the kernel's recursive make; `-C`
# injects a bare `w` token that the kernel make treats as a goal.
# The sandbox has no `cc` symlink; libkrunfw's Makefile links the firmware .so
# with $(CC) (default cc), so force gcc. The kernel sub-make already defaults to
# gcc, and forwarding CC=gcc to it is harmless.
make CC=gcc -j"$(nproc)"
# Install to lib (not the Makefile's default lib64), matching the repo convention.
make CC=gcc install PREFIX=/usr DESTDIR="$OUTPUT_DIR" LIBDIR_Linux=lib
