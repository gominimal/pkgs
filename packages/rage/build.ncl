let { standaloneTest, subsetOf, Attrs, BuildSpec, Local, OutputBin, Source, Test, .. } = import "minimal.ncl" in
let age = import "../age/build.ncl" in
let base-build = import "../base-build/build.ncl" in
let bash-bootstrap = import "../bash-bootstrap/build.ncl" in
let diffutils = import "../diffutils/build.ncl" in
let rust = import "../rust/build.ncl" in
let toolchain = import "../toolchain/build.ncl" in

let gcc-runtime = import "../gcc-runtime/build.ncl" in
let glibc = import "../glibc/build.ncl" in

let version = "0.13.0" in
{
  name = "rage",
  build_deps = [
    { file = "build.sh" } | Local,
    {
      url = "gs://minimal-staging-archives/str4d/rage/v%{version}.tar.gz",
      sha256 = "de27faca0514d83d89ab42cd52657e263b0e0b4434accb621cf571df6a803ff8",
      extract = true,
      strip_prefix = "rage-%{version}",
    } | Source,
    base-build,
    rust,
    toolchain,
  ],

  runtime_deps = [
    glibc,
    subsetOf gcc-runtime ["libgcc"],
  ],

  cmd = "./build.sh",

  outputs = {
    rage = { glob = "usr/bin/rage" } | OutputBin,
    rage-keygen = { glob = "usr/bin/rage-keygen" } | OutputBin,
  },
  attrs =
    {
      upstream_version = version,
      license_spdx = "MIT OR Apache-2.0",
      source_provenance = {
        category = 'GithubRepo,
        owner = "str4d",
        repo = "rage",
      },
    } | Attrs,

  # rage is the Rust implementation of the age format; these tests check it
  # against our Go age in both directions, with the post-quantum keys both
  # now generate by default.
  tests = {
    smoketest = standaloneTest "/bin/rage --version",

    roundtrip_pq =
      {
        class = 'Standalone,
        test_deps = [age, bash-bootstrap, diffutils],
        cmds = [
          [
            "/bin/bash",
            "-ec",
            m%"echo uwu_text > plaintext
/bin/rage-keygen -o key.txt
r=$(/bin/rage-keygen -y key.txt)
case "$r" in age1pq1*) ;; *) echo "default key is not post-quantum: $r"; exit 1 ;; esac
/bin/rage -e -r "$r" -o ciphertext plaintext
/bin/rage -d -i key.txt -o plaintext2 ciphertext
/bin/diff -q plaintext plaintext2"%
          ],
        ],
      } | Test,

    rage_to_age =
      {
        class = 'Standalone,
        test_deps = [age, bash-bootstrap, diffutils],
        cmds = [
          [
            "/bin/bash",
            "-ec",
            m%"echo uwu_text > plaintext
/bin/rage-keygen -o key.txt
/bin/rage -e -r "$(/bin/rage-keygen -y key.txt)" -o ciphertext plaintext
/bin/age -d -i key.txt -o plaintext2 ciphertext
/bin/diff -q plaintext plaintext2"%
          ],
        ],
      } | Test,

    age_to_rage =
      {
        class = 'Standalone,
        test_deps = [age, bash-bootstrap, diffutils],
        cmds = [
          [
            "/bin/bash",
            "-ec",
            m%"echo uwu_text > plaintext
/bin/age-keygen -o key.txt
/bin/age -e -r "$(/bin/age-keygen -y key.txt)" -o ciphertext plaintext
/bin/rage -d -i key.txt -o plaintext2 ciphertext
/bin/diff -q plaintext plaintext2"%
          ],
        ],
      } | Test,

    pqc_required_refuses_x25519 =
      {
        class = 'Standalone,
        test_deps = [age, bash-bootstrap, diffutils],
        cmds = [
          [
            "/bin/bash",
            "-ec",
            m%"echo uwu_text > plaintext
/bin/rage-keygen --pq=false -o old.txt
r=$(/bin/rage-keygen -y old.txt)
case "$r" in age1pq1*) echo "--pq=false still made a post-quantum key"; exit 1 ;; esac
if AGE_PQC_REQUIRED=YES /bin/rage -e -r "$r" -o ciphertext plaintext; then
  echo "AGE_PQC_REQUIRED=YES encrypted to a classic X25519 recipient"; exit 1
fi"%
          ],
        ],
      } | Test,
  },
} | BuildSpec
