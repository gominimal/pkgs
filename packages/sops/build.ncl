# Imported from Wolfi `sops` by `pkgmgr import-wolfi` (go build),
# with outputs + runtime_deps refined from a verified `minimal package` build.
let { Attrs, BuildSpec, Local, Needs, OutputBin, Source, Test, .. } = import "minimal.ncl" in
let base-build = import "../base-build/build.ncl" in
let bash-bootstrap = import "../bash-bootstrap/build.ncl" in
let go = import "../go/build.ncl" in
let patch = import "../patch/build.ncl" in
let toolchain = import "../toolchain/build.ncl" in
let glibc = import "../glibc/build.ncl" in
let version = "3.13.3" in
{
  name = "sops",
  build_deps = [
    { file = "build.sh" } | Local,
    # GHSA-jgf3-f6rg-8x3h (no upstream fix): decrypting an untrusted file
    # whose metadata names an hc_vault key sends the user's Vault token
    # (~/.vault-token, VAULT_TOKEN) to the file's vault_address. Upstream's
    # SOPS_HC_VAULT_ALLOWLIST (3.13.0, getsops/sops#2164) is opt-in, default
    # "all"; the advisory says a future release will default it to "none".
    # This patch makes "none" the default now. Vault users opt in exactly as
    # upstream documents: SOPS_HC_VAULT_ALLOWLIST=<trusted address prefixes>
    # (or "all"). Drop it once upstream's default is "none".
    { file = "0001-hcvault-default-allowlist-none.patch" } | Local,
    {
      url = "gs://minimal-staging-archives/getsops/sops/v%{version}.tar.gz",
      sha256 = "49811c5ed80f6b4d4e98cef98e3f7378406aa692fd773dfb72ad1b4dfb940448",
      extract = true,
      strip_prefix = "sops-%{version}",
    } | Source,
    base-build,
    go,
    patch,
    toolchain,
  ],
  needs =
    {
      dns = {},
      internet = {},
    } | Needs,
  cmd = "./build.sh",
  outputs = {
    sops = { glob = "usr/bin/sops" } | OutputBin,
  },
  runtime_deps = [glibc],
  attrs =
    {
      upstream_version = version,
      source_provenance = { category = 'GithubRepo, owner = "getsops", repo = "sops" },
      license_spdx = "MPL-2.0",
    } | Attrs,
  tests = {
    smoke =
      {
        class = 'Standalone,
        test_deps = [bash-bootstrap],
        cmds = [
          # Smoke test ported from the Wolfi recipe's test block.
          ["/bin/bash", "-c", "sops --version\nsops --help"],
        ],
      } | Test,
    # The carried patch is in the binary: with no SOPS_HC_VAULT_ALLOWLIST, a
    # file naming a Vault server is refused before any request; with "all"
    # (the opt-out) and a token, sops sends the request, which fails to connect.
    # Requiring the dial error means a parse or token failure cannot pass as
    # the opt-out working.
    vault_allowlist_default_none =
      {
        class = 'Standalone,
        test_deps = [bash-bootstrap],
        cmds = [
          [
            "/bin/bash",
            "-c",
            m%"
              printf '%s\n' \
                'foo: ENC[AES256_GCM,data:AAAA,iv:AAAAAAAAAAAAAAAAAAAAAA==,tag:AAAAAAAAAAAAAAAAAAAAAA==,type:str]' \
                'sops:' \
                '    hc_vault:' \
                '        - vault_address: http://127.0.0.1:1' \
                '          engine_path: sops' \
                '          key_name: k' \
                '          created_at: "2026-01-01T00:00:00Z"' \
                '          enc: vault:v1:AAAA' \
                '    lastmodified: "2026-01-01T00:00:00Z"' \
                '    mac: ENC[AES256_GCM,data:AAAA,iv:AAAAAAAAAAAAAAAAAAAAAA==,tag:AAAAAAAAAAAAAAAAAAAAAA==,type:str]' \
                '    version: 3.13.3' > vault.enc.yaml
              unset SOPS_HC_VAULT_ALLOWLIST
              if out=$(sops decrypt vault.enc.yaml 2>&1); then
                echo "decrypt unexpectedly succeeded"; exit 1
              fi
              # sops wraps each key's error across "| " lines; match the joined text.
              shopt -s extglob
              flat=${out//[$'\n'|]/ }; flat=${flat//+( )/ }
              case "$flat" in
                *"is not allowed by SOPS_HC_VAULT_ALLOWLIST"*) ;;
                *) echo "default did not refuse the Vault address:"; echo "$out"; exit 1 ;;
              esac
              if out=$(SOPS_HC_VAULT_ALLOWLIST=all VAULT_TOKEN=dummy sops decrypt vault.enc.yaml 2>&1); then
                echo "decrypt unexpectedly succeeded"; exit 1
              fi
              flat=${out//[$'\n'|]/ }; flat=${flat//+( )/ }
              case "$flat" in
                *"is not allowed by"*) echo "opt-out did not lift the allowlist:"; echo "$out"; exit 1 ;;
                *"dial tcp 127.0.0.1:1"*) ;;
                *) echo "opt-out did not reach the Vault request:"; echo "$out"; exit 1 ;;
              esac
            "%,
          ],
        ],
      } | Test,
  },
} | BuildSpec
