let { standaloneTest, subsetOf, Attrs, BuildSpec, Local, OutputBin, OutputData, Source, Test, .. } = import "minimal.ncl" in
let base-build = import "../base-build/build.ncl" in
let which = import "../which/build.ncl" in
let bash-bootstrap = import "../bash-bootstrap/build.ncl" in
let coreutils = import "../coreutils/build.ncl" in
let diffutils = import "../diffutils/build.ncl" in
let findutils = import "../findutils/build.ncl" in
let grep = import "../grep/build.ncl" in
let glibc = import "../glibc/build.ncl" in
let libglvnd = import "../libglvnd/build.ncl" in
let libx11 = import "../libx11/build.ncl" in
let llvm-22 = import "../llvm-22/build.ncl" in
let lua51 = import "../lua51/build.ncl" in
let lua52 = import "../lua52/build.ncl" in
let lua53 = import "../lua53/build.ncl" in
let lua54 = import "../lua54/build.ncl" in
let lua55 = import "../lua55/build.ncl" in
let make = import "../make/build.ncl" in
let patch = import "../patch/build.ncl" in
let raygui = import "../raygui/build.ncl" in
let raylib = import "../raylib/build.ncl" in
let toolchain = import "../toolchain/build.ncl" in
let util-linux = import "../util-linux/build.ncl" in

let version = "dev-2026-12" in
# Odin stamps its own `ODIN_VERSION` from the month of the release commit.
# Pinned here so the build does not read the wall clock (see build.sh). Derived
# from `version` (`dev-YYYY-MM[x]` -> `YYYY-MM`) so an automated bump, which
# only rewrites `version`, cannot leave it stale. A tag of any other shape
# fails evaluation here rather than stamping a wrong date; build.sh re-checks.
let version_date =
  let d = std.string.substring 4 11 version in
  if std.string.is_match "^dev-[0-9]{4}-(0[1-9]|1[0-2])[a-z]?$" version then
    d
  else
    std.fail_with "odin: version %{version} is not dev-YYYY-MM[x]; cannot derive version_date"
in
# Matches the version upstream's vendor/box2d/build_box2d.sh pins.
let box2d_version = "3.2.0" in
{
  name = "odin",

  build_deps = [
    { file = "build.sh" } | Local,
    { file = "odin-deterministic-serial-thread-pool.patch" } | Local,
    {
      url = "https://github.com/odin-lang/Odin/archive/refs/tags/%{version}.tar.gz",
      sha256 = "7e696509647cba80d67648ed65ae2302c490d50c6132314ba69fdacec38f5c1c",
      extract = true,
      strip_prefix = "Odin-%{version}",
    } | Source,
    # vendor/box2d carries bindings but no Linux library, and no C source to
    # build one from -- upstream's build_box2d.sh downloads this same tarball.
    {
      url = "https://github.com/erincatto/box2d/archive/refs/tags/v%{box2d_version}.tar.gz",
      sha256 = "ffec747b27a2267016f8d0240d658c82d187fb2271fa0f69fcbe53fbc067180d",
      extract = true,
    } | Source,
    base-build,
    which, # the build runs `which` (gominimal/pkgs#2031)
    # odin supports LLVM 17-22 (build_odin.sh SUPPORTED_LLVM_VERSIONS, unchanged through
    # dev-2026-12 and master; LLVM 23 support is odin-lang/Odin#7491, open). The default
    # llvm is 23, so odin builds on the prefixed llvm-22 and build.sh points every LLVM
    # tool it uses, at build time and at run time, at /usr/lib/llvm-22.
    llvm-22,
    make, # vendor/{stb,cgltf}/src ship Makefiles we build the bindings' C libs with
    patch,
    # vendor/raylib carries bindings and checked-in binaries but no C source at
    # all, so unlike the other vendor libraries there is nothing to compile in
    # place -- the libraries come from these packages instead. raygui's wasm
    # archive is copied into the tree; on Linux the bindings link it as
    # `system:raygui`, hence its `libs` in runtime_deps too.
    raygui,
    raylib,
    toolchain,
  ],

  runtime_deps = [
    # `odin build` shells out to `clang` to link every program it compiles, and
    # clang in turn needs binutils' `ld` plus gcc's crt objects and libgcc — so
    # the whole C toolchain is needed wherever odin runs, not just to build it.
    toolchain,
    # libs: the compiler itself links against llvm-22's shared libLLVM (RUNPATH
    # /usr/lib/llvm-22/lib), plus clang's resource dir.
    # bins: the `clang` driver above, `ld.lld` for `-linker:lld` and `wasm-ld` for
    # wasm targets. build.sh patches odin to run them as /usr/lib/llvm-22/bin/...,
    # since llvm-22 puts nothing on PATH and a bare `clang` would be the default
    # llvm's (23) wherever that is also installed.
    subsetOf llvm-22 ["bins", "libs"],
    # vendor:lua links the bundled library only on Linux/amd64; every other
    # target falls back to `system:lua<ver>`, which needs liblua5.N.so present
    # wherever odin runs. Runtime rather than build deps so that fallback
    # resolves -- and since runtime_deps are injected into the build too, this
    # is also what supplies the libraries copied into the vendor tree on amd64.
    lua51,
    lua52,
    lua53,
    lua54,
    lua55,
    # vendor:raylib's raygui bindings link `system:raygui` on Linux (after
    # dev-2026-07a; that release used a copy in the vendor tree), so
    # libraygui.so has to be on the library path wherever `odin build` links
    # them. Its own runtime_deps bring raylib along.
    subsetOf raygui ["libs"],
    # vendor:raylib's bindings declare `system:X11`, and the static libraylib.a
    # we ship pulls in libGL, so `odin build` on anything importing it needs
    # both present -- the same reasoning as the lua fallback above. Only the
    # `libs` output of each: the headers and pkgconfig files are build-time
    # concerns, and taking libglvnd whole would drag mesa's drivers in behind it
    # for a linkage that only needs libGL.so.1.
    subsetOf libglvnd ["libs"],
    subsetOf libx11 ["libs"],
  ],

  cmd = "./build.sh",
  build_args = {
    include version,
    include version_date,
    include box2d_version,
  },

  outputs = {
    # Symlink into the collection tree below: `odin` finds its ODIN_ROOT by
    # reading /proc/self/exe, which resolves symlinks.
    odin = { glob = "usr/bin/odin" } | OutputBin,
    odin_bin = { glob = "usr/lib/odin/odin" } | OutputBin,

    base_collection = { glob = "usr/lib/odin/base/**" } | OutputData,
    core_collection = { glob = "usr/lib/odin/core/**" } | OutputData,
    # vendor ships prebuilt static/shared libraries for the bindings it wraps.
    vendor_collection = { glob = "usr/lib/odin/vendor/**", allow_executable = true } | OutputData,
    examples = { glob = "usr/lib/odin/examples/**" } | OutputData,
    license = { glob = "usr/lib/odin/LICENSE" } | OutputData,
  },

  attrs =
    {
      upstream_version = version,
      license_spdx = "BSD-3-Clause",
      source_provenance = {
        category = 'GithubRepo,
        owner = "odin-lang",
        repo = "Odin",
      },
    } | Attrs,

  tests = {
    smoketest = standaloneTest "/bin/odin version",

    compile_run =
      {
        class = 'Standalone,
        test_deps = [bash-bootstrap, glibc],
        cmds = [
          ["/bin/bash", "-c", "printf 'package main\\nimport \"core:fmt\"\\nmain :: proc() { fmt.println(\"ok\") }\\n' > hellope.odin"],
          ["/bin/odin", "run", "hellope.odin", "-file"],
        ],
      } | Test,

    # The linker driver is llvm-22's clang by absolute path: with no clang on PATH
    # (nothing in this closure puts one there), `odin build` still links, the
    # compiler reports LLVM 22, and a wasm target links through llvm-22's wasm-ld.
    llvm22_toolchain =
      {
        class = 'Standalone,
        test_deps = [bash-bootstrap, glibc, coreutils, grep],
        cmds = [
          ["/bin/bash", "-c", "if command -v clang || command -v wasm-ld; then exit 1; fi"],
          ["/bin/bash", "-c", "set -eu; /bin/odin report | tee report.txt; grep -E 'LLVM:? *22\\.' report.txt"],
          ["/bin/bash", "-c", "printf 'package main\\nimport \"core:fmt\"\\nmain :: proc() { fmt.println(\"hellope llvm-22\") }\\n' > h.odin"],
          ["/bin/bash", "-c", "set -eu; unset ODIN_CLANG_PATH; /bin/odin build h.odin -file -out:h; ./h | grep -qx 'hellope llvm-22'"],
          ["/bin/bash", "-c", "set -eu; /bin/odin build h.odin -file -target:js_wasm32 -out:h.wasm; test -s h.wasm"],
        ],
      } | Test,

    # Every Odin package in this registry gets its reproducibility from
    # `-no-threaded-checker`, which the patch above turns into a full
    # serialisation of the compiler. Upstream's flag only covers the
    # procedure-body pass; the parser and entity-collection phases keep racing
    # for entity ids, and those ids order the emitted module -- so the same
    # source produces a differently laid out binary each run. `setarch -R` is
    # the other half: codegen also walks pointer-keyed maps, so the order
    # follows heap addresses too. Compile twice, require a byte-identical
    # result, and this stops being something a consumer has to rediscover.
    # Both compilations have to write to the same `-out:` path, which odin bakes
    # into the binary -- two names, two different results, determinism or not.
    deterministic_output =
      {
        class = 'Standalone,
        test_deps = [bash-bootstrap, glibc, util-linux, coreutils],
        cmds = [
          ["/bin/bash", "-c", "printf 'package main\\nimport \"core:fmt\"\\nmain :: proc() { fmt.println(\"ok\") }\\n' > det.odin"],
          ["/bin/bash", "-c", "set -eu; build() { setarch --addr-no-randomize /bin/odin build det.odin -file -out:det -o:speed -no-threaded-checker -extra-linker-flags:'-Wl,--build-id=none'; }; build; cp det det.first; build; test \"$(sha256sum < det)\" = \"$(sha256sum < det.first)\""],
        ],
      } | Test,

    # Links against the vendor C libraries this package builds from source.
    # Upstream ships no Linux build of stb or cgltf, so against upstream's own
    # tree this fails at compile time with "Could not find the compiled STB
    # libraries" -- it guards the vendor build, not just the bindings.
    vendor_link =
      {
        class = 'Standalone,
        test_deps = [bash-bootstrap, glibc],
        cmds = [
          ["/bin/bash", "-c", "printf 'package main\\nimport stbi \"vendor:stb/image\"\\nimport \"vendor:cgltf\"\\nimport b3 \"vendor:box3d\"\\nimport b2 \"vendor:box2d\"\\nmain :: proc() {\\n_ = stbi.failure_reason()\\ncgltf.free(nil)\\n_ = b3.GetVersion()\\n_ = b2.GetByteCount()\\n}\\n' > vendor.odin"],
          ["/bin/odin", "build", "vendor.odin", "-file"],
        ],
      } | Test,

    # vendor:raylib is the one binding whose link needs libraries from outside
    # the vendor tree (system:X11 plus libGL, via the static archive), so it is
    # the only one that can regress on runtime_deps alone. vendor_link covers
    # stb/cgltf/box2d/box3d, which link nothing external; without this, dropping
    # the X11/GL entries above would break every raylib user silently. The raygui
    # call links `system:raygui`, which only the raygui runtime dep satisfies.
    # Links but does not run -- there is no display in the sandbox.
    vendor_link_raylib =
      {
        class = 'Standalone,
        test_deps = [bash-bootstrap, glibc],
        cmds = [
          ["/bin/bash", "-c", "printf 'package main\\nimport rl \"vendor:raylib\"\\nmain :: proc() { _ = rl.GetRandomValue(1, 1); _ = rl.GuiIsLocked() }\\n' > rl.odin"],
          ["/bin/odin", "build", "rl.odin", "-file"],
        ],
      } | Test,

    # Existence checks cannot tell our libraries from upstream's, since both
    # land at the same paths. This compares the vendor copies byte-for-byte
    # against what the source-built packages emit, so reintroducing a checked-in
    # blob fails here instead of shipping.
    vendor_provenance =
      {
        class = 'Standalone,
        test_deps = [bash-bootstrap, lua51, lua52, lua53, lua54, lua55, raygui, raylib, coreutils, diffutils],
        cmds = [
          ["/bin/bash", "-c", "set -eu; V=$(/bin/odin root)/vendor; case $(uname -m) in x86_64) RL=linux;; *) RL=linux-arm64;; esac; cmp $V/raylib/$RL/libraylib.a /usr/lib/libraylib.a; cmp $V/raylib/$RL/libraylib.so.620 /usr/lib/libraylib.so.6.2.0"],
          ["/bin/bash", "-c", "set -eu; V=$(/bin/odin root)/vendor; cmp $V/raylib/wasm/libraylib.web.a /usr/lib/emscripten/libraylib.web.a; cmp $V/raylib/wasm/libraygui.a /usr/lib/emscripten/libraygui.a"],
          # lua is bundled on amd64 only; elsewhere the bindings use system:lua.
          ["/bin/bash", "-c", "set -eu; [ $(uname -m) = x86_64 ] || exit 0; V=$(/bin/odin root)/vendor; for s in 5.1:5.1 5.2:52 5.3:53 5.4:54 5.5:55; do a=${s%:*}; b=${s#*:}; cmp $V/lua/$a/linux/liblua$b.a /usr/lib/liblua$a.a; cmp $V/lua/$a/linux/liblua$b.so /usr/lib/liblua$a.so; done"],
        ],
      } | Test,

    # Asserts the shape of the vendor tree: every library we ship is one we built
    # from source, and every artifact we deliberately drop (Windows, macOS, the
    # other Linux arch) is gone. Pins the de-blobbing so a future version bump
    # that reintroduces upstream's prebuilts fails here rather than shipping
    # silently.
    vendor_tree =
      {
        class = 'Standalone,
        test_deps = [bash-bootstrap, coreutils, findutils],
        cmds = [
          # Native libraries built from the vendored C source. box2d is one
          # library per arch since 3.2, which picks AVX2 or SSE2 at run time.
          ["/bin/bash", "-c", "set -eu; V=$(/bin/odin root)/vendor; case $(uname -m) in x86_64) A=linux-amd64; B2=box2d_other_amd64.a;; *) A=linux-arm64; B2=box2d_other.a;; esac; test -f $V/box3d/lib/$A/libbox3d.a; test -f $V/stb/lib/stb_image.a; test -f $V/cgltf/lib/cgltf.a; test -f $V/box2d/lib/$B2"],

          # raylib, which upstream ships only as binaries. raygui is linked as
          # `system:raygui` from its own package, so no copy belongs here.
          ["/bin/bash", "-c", "set -eu; V=$(/bin/odin root)/vendor; case $(uname -m) in x86_64) RL=linux; test ! -e $V/raylib/linux-arm64;; *) RL=linux-arm64; test ! -e $V/raylib/linux/libraylib.a;; esac; test -f $V/raylib/$RL/libraylib.a; test -f $V/raylib/$RL/libraylib.so.620; test ! -e $V/raylib/linux/libraygui.a; test ! -e $V/raylib/linux/libraygui.so"],

          # Every wasm artifact is rebuilt from source as well -- the objects
          # from plain clang, the two raylib archives through emscripten.
          # stb_image_resize became stb_image_resize2 after dev-2026-07a.
          ["/bin/bash", "-c", "set -eu; V=$(/bin/odin root)/vendor; test -f $V/box2d/lib/box2d_wasm.o; test -f $V/box2d/lib/box2d_wasm_simd.o; test -f $V/box3d/lib/box3d_wasm.o; test -f $V/cgltf/lib/cgltf_wasm.o; for o in image image_resize2 image_write rect_pack sprintf truetype vorbis; do test -f $V/stb/lib/stb_${o}_wasm.o; done; test -f $V/raylib/wasm/libraylib.web.a; test -f $V/raylib/wasm/libraygui.a"],

          # lua only has a bundled library to build on amd64; elsewhere the
          # bindings fall back to system:lua<ver>.
          ["/bin/bash", "-c", "set -eu; V=$(/bin/odin root)/vendor; if [ $(uname -m) = x86_64 ]; then test -f $V/lua/5.4/linux/liblua54.a; test -f $V/lua/5.5/linux/liblua55.a; else test ! -e $V/lua/5.4/linux; test ! -e $V/lua/5.5/linux; fi"],

          # Everything we deliberately drop.
          ["/bin/bash", "-c", "set -eu; V=$(/bin/odin root)/vendor; case $(uname -m) in x86_64) OTHER=linux-arm64;; *) OTHER=linux-amd64;; esac; test ! -e $V/box3d/lib/$OTHER; test ! -e $V/raylib/macos; test ! -e $V/android/java/classes.dex; test -z \"$(find $V -type d -name darwin)\"; test -z \"$(find $V -type f \\( -name '*.dll' -o -name '*.lib' -o -name '*.exe' -o -name '*.pdb' \\))\""],
        ],
      } | Test,
  },
} | BuildSpec
