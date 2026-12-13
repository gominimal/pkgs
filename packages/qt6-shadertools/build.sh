#!/bin/bash
set -euo pipefail

case $(uname -m) in
  x86_64)  MARCH="-march=x86-64-v3" ;;
  aarch64) MARCH="-march=armv8-a" ;;
  *)       MARCH="" ;;
esac
export CFLAGS="$MARCH -O2 -pipe -gno-record-gcc-switches -ffile-prefix-map=$(pwd)=/builddir"
export CXXFLAGS="${CFLAGS}"
export LDFLAGS="-Wl,--build-id=none"

# A Qt add-on module configures against the installed qt6-base (its
# Qt6BuildInternals carry the install layout and the build flags).
cmake -S . -B build -G Ninja \
  -DCMAKE_BUILD_TYPE=Release \
  -DCMAKE_INSTALL_PREFIX=/usr \
  -DCMAKE_INTERPROCEDURAL_OPTIMIZATION=OFF \
  -DQT_BUILD_EXAMPLES=OFF \
  -DQT_BUILD_TESTS=OFF \
  -DQT_GENERATE_SBOM=OFF

cat build/config.summary || true

ninja -C build
DESTDIR="$OUTPUT_DIR" ninja -C build install

# One line per section: the build log drops lines from long bursts.
cd "$OUTPUT_DIR"
echo "=== qt6-shadertools: dirs: $(find . -mindepth 1 \( -type f -o -type l \) | grep -vE '^\./usr/include/qt6/' | sed -E 's|/[^/]*$||' | sort | uniq -c | awk '{printf "%s:%s ", $2, $1}')"
echo "=== qt6-shadertools: bins: $(ls usr/bin usr/lib/qt6/bin usr/lib/qt6/libexec 2>&1 | tr '\n' ' ')"
echo "=== qt6-shadertools: lib: $(ls usr/lib 2>&1 | tr '\n' ' ')"
echo "=== qt6-shadertools: NEEDED: $(find . -type f \( -name '*.so*' -o -perm -u+x \) -print0 |
  xargs -0 readelf -d 2>/dev/null | sed -n 's/.*Shared library: \[\(.*\)\]/\1/p' | sort -u | tr '\n' ' ' || true)"
echo "=== qt6-shadertools: end ==="
