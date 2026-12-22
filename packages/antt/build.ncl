let { subsetOf, Attrs, BuildSpec, Local, Needs, OutputBin, OutputData, Source, Test, .. } = import "minimal.ncl" in
let base = import "../base/build.ncl" in
let base-build = import "../base-build/build.ncl" in
let bash-bootstrap = import "../bash-bootstrap/build.ncl" in
let coreutils = import "../coreutils/build.ncl" in
let gcc-runtime = import "../gcc-runtime/build.ncl" in
let glibc = import "../glibc/build.ncl" in
let rust = import "../rust/build.ncl" in
let toolchain = import "../toolchain/build.ncl" in

# The date of the anthropics/rattle main commit this builds (3237c149). Upstream
# publishes no releases or tags, so the version is the commit's date.
let version = "20261217" in
let rattle_sha = "3237c1496bb7566637d2bacf51c67d8c984d4e56" in
{
  name = "antt",
  # AnTT, the proof assistant (Cartesian cubical type theory) in which Rattle's
  # contracts and proofs are written: `antt` (checker, evaluator, language
  # server) and `antt-core`, which rechecks the core terms that `antt check`
  # wrote with the slow kernel. Upstream calls it a research preview, not
  # maintained, and tests only x86-64 Linux.
  #
  # AnTT lives in the antt/ folder of the rattle monorepo. Its standard library,
  # lib/, is installed under /usr/share/antt/lib; a project mounts it as `std`
  # (`"mounts": {"std": "/usr/share/antt/lib"}` in antt-project.json).
  build_deps = [
    { file = "build.sh" } | Local,
    {
      url = "https://github.com/anthropics/rattle/archive/%{rattle_sha}.tar.gz",
      sha256 = "4e5d430bc3da0ac290af65d97899923e08cb2941e95258d198666c8b752446f0",
      extract = true,
      strip_prefix = "rattle-%{rattle_sha}",
    } | Source,
    base-build,
    rust,
    # mimalloc, the antt binary's allocator, is C (built by the cc crate).
    toolchain,
  ],
  runtime_deps = [
    glibc,
    subsetOf gcc-runtime ["libgcc"],
  ],
  # cargo fetches the crates in antt/Cargo.lock (libc, mimalloc, serde_json,
  # num-bigint and their dependencies).
  needs =
    {
      dns = {},
      internet = {},
    } | Needs,

  cmd = "./build.sh",
  build_args = {
    include version,
  },
  outputs = {
    antt = { glob = "usr/bin/antt" } | OutputBin,
    antt-core = { glob = "usr/bin/antt-core" } | OutputBin,
    lib = { glob = "usr/share/antt/lib/**" } | OutputData,
    licenses = { glob = "usr/share/doc/antt/**" } | OutputData,
  },

  attrs =
    {
      upstream_version = version,
      # AnTT is Apache-2.0. The shipped lib/ transcribes statements from Lean
      # core, mathlib, Batteries and redtt (Apache-2.0) and Agda's cubical
      # library (MIT); antt/NOTICE.md lists them, and build.sh installs each
      # licence under /usr/share/doc/antt.
      license_spdx = "Apache-2.0 AND MIT",
      source_provenance = {
        category = 'GithubRepo,
        owner = "anthropics",
        repo = "rattle",
      },
      build_cost_multiple = 3,
    } | Attrs,

  tests = {
    # The README's example, checked against the installed std: a higher
    # inductive type with a path constructor, and a closed computation. The
    # same file with a false total must be refused, so the pass is the checker's
    # verdict, not an empty run. antt-core then rechecks `total` with the slow
    # kernel from the cache that `antt check` wrote.
    readme_example =
      {
        class = 'Standalone,
        test_deps = [base, bash-bootstrap, coreutils],
        cmds = [
          [
            "/bin/bash",
            "-c",
            m%"
              set -eu
              t="$(mktemp -d)"
              cd "$t"
              mkdir src
              printf '{"name": "bag", "mounts": {"std": "/usr/share/antt/lib"}}\n' > antt-project.json
              cat > src/Lib.antt <<'ANTT'
from std.Nat use add_left_comm, zero, ℕ, ◌+◌
from std.Path use refl, ◌≡◌

infixr 5 ◌∷◌
data Bag : Type 0 where
  [] : Bag
  ◌∷◌ : ℕ → Bag → Bag
  -- A path constructor establishing that `Bag` is unordered
  swap : (x y : ℕ) (xs : Bag) → x ∷ y ∷ xs ≡ y ∷ x ∷ xs

sum : Bag → ℕ
sum [] = zero
sum (x ∷ xs) = x + sum xs
-- Goal               : sum (x ∷ y ∷ xs) ≡ sum (y ∷ x ∷ xs)
-- Goal (normal form) : x + (y + sum xs) ≡ y + (x + sum xs)
-- add_left_comm      : (n m k : ℕ) → n + (m + k) ≡ m + (n + k)
sum (swap x y xs i) = add_left_comm x y (sum xs) i

total : sum (7 ∷ 8 ∷ 9 ∷ []) ≡ 24
-- `sum` is opaque to the normalizer unless we ask to unfold it
unfolding sum
total = refl
ANTT
              export ANTT_CACHE_DIR="$t/cache"
              antt check src
              antt-core --show bag.total "$ANTT_CACHE_DIR"
              sed -i 's/≡ 24$/≡ 25/' src/Lib.antt
              grep -q '≡ 25$' src/Lib.antt
              if ANTT_CACHE_DIR="$t/cache2" antt check src; then
                echo "antt accepted sum [7, 8, 9] = 25" >&2
                exit 1
              fi
            "%
          ],
        ],
      } | Test,
  },
} | BuildSpec
