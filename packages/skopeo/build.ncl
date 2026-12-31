let { Attrs, BuildSpec, Local, OutputBin, OutputData, Source, Test, .. } = import "minimal.ncl" in
let base-build = import "../base-build/build.ncl" in
let bash-bootstrap = import "../bash-bootstrap/build.ncl" in
let coreutils = import "../coreutils/build.ncl" in
let diffutils = import "../diffutils/build.ncl" in
let grep = import "../grep/build.ncl" in
let sed = import "../sed/build.ncl" in
let go = import "../go/build.ncl" in
let make = import "../make/build.ncl" in
let pkgconf = import "../pkgconf/build.ncl" in
let toolchain = import "../toolchain/build.ncl" in

let glibc = import "../glibc/build.ncl" in
let ca-certificates = import "../ca-certificates/build.ncl" in

let version = "1.25.2" in
{
  name = "skopeo",
  build_deps = [
    { file = "build.sh" } | Local,
    {
      url = "gs://minimal-staging-archives/containers/skopeo/v%{version}.tar.gz",
      sha256 = "d2ebe154195934908e2dd8d992bfda5dc554e1f5d8586c49b6a931fd69563d24",
      extract = true,
      strip_prefix = "skopeo-%{version}",
    } | Source,
    base-build,
    go,
    make,
    pkgconf,
    toolchain,
  ],

  runtime_deps = [
    glibc,
    # Verifies TLS against /etc/ssl/certs at runtime; see AGENTS.md "Trust store".
    ca-certificates,
  ],

  cmd = "./build.sh",

  outputs = {
    skopeo = { glob = "usr/bin/skopeo" } | OutputBin,

    bash_completion = { glob = "usr/share/bash-completion/completions/skopeo" } | OutputData,
    fish_completion = { glob = "usr/share/fish/vendor_completions.d/skopeo.fish" } | OutputData,
    zsh_completion = { glob = "usr/share/zsh/site-functions/_skopeo" } | OutputData,
  },
  attrs =
    {
      upstream_version = version,
      license_spdx = "Apache-2.0",
      source_provenance = {
        category = 'GithubRepo,
        owner = "podman-container-tools",
        repo = "skopeo",
      },
      build_cost_multiple = 2,
    } | Attrs,

  tests = {
    # The policy decides what may be copied, and a blob must match its digest.
    policy_and_digests =
      {
        class = 'Standalone,
        test_deps = [bash-bootstrap, coreutils, diffutils, grep, sed],
        cmds = [
          [
            "/bin/bash",
            "-c",
            m%"
              set -eu
              exec 3>&2
              # Reports on 3, so a caller can redirect the refused command's own output.
              refuse() { if "$@"; then echo "accepted but must be refused: $*" >&3; exit 1; fi; }
              mkdir src
              printf '{"architecture":"amd64","os":"linux","config":{},"rootfs":{"type":"layers","diff_ids":[]}}' > config
              d=$(sha256sum config | cut -d' ' -f1)
              cp config src/$d
              printf 'Directory Transport Version: 1.1\n' > src/version
              printf '{"schemaVersion":2,"mediaType":"application/vnd.oci.image.manifest.v1+json","config":{"mediaType":"application/vnd.oci.image.config.v1+json","digest":"sha256:%s","size":%s},"layers":[]}' "$d" "$(wc -c < config | tr -d ' ')" > src/manifest.json
              echo '{"default":[{"type":"insecureAcceptAnything"}]}' > accept.json
              echo '{"default":[{"type":"reject"}]}' > reject.json
              copy() { skopeo --tmpdir "$PWD" --policy "$1" copy "dir:$2" "dir:$3"; }
              copy accept.json src out
              cmp src/$d out/$d
              refuse copy reject.json src out-rejected 2> reject.log
              grep -q 'rejected by policy' reject.log
              # Same size, other bytes: the blob no longer has the digest the manifest names.
              cp -r src tampered
              sed 's/amd64/arm64/' config > tampered/$d
              refuse copy accept.json tampered out-tampered 2> tampered.log
              grep -q 'does not match expected' tampered.log
            "%,
          ],
        ],
      } | Test,
  },
} | BuildSpec
