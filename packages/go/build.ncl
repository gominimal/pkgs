let { Attrs, BuildSpec, Local, Needs, OutputBin, OutputData, Source, Test, .. } = import "minimal.ncl" in
let { target, .. } = import "config.ncl" in
let base-build = import "../base-build/build.ncl" in
let bash-bootstrap = import "../bash-bootstrap/build.ncl" in
let coreutils = import "../coreutils/build.ncl" in
let toolchain = import "../toolchain/build.ncl" in
# Both arches bootstrap from go-1.24.9, gen-13 of gominimal/bootstrap: the top of the Go ladder,
# built from source on the hex0-rooted toolchain and reproduced on two machines (see that package).
let go-1-24-9 = import "../go-1.24.9/build.ncl" in
let git = import "../git/build.ncl" in

let version = "1.27.5" in
let variants = {
  # Bumping go means updating `version` and `source_sha256` only.  The bootstrap pins change
  # only when go's minimum bootstrap version (src/cmd/dist/buildtool.go) moves past 1.24.
  source_url = "https://go.dev/dl/go%{version}.src.tar.gz",
  source_sha256 = "72b8bac669666b1a72706f0703babf8936f316183afd4cdc479adb2a59b34779",
}
in
{
  name = "go",
  build_deps = [
    { file = "build.sh" } | Local,
    go-1-24-9,
    {
      url = variants.source_url,
      sha256 = variants.source_sha256,
    } | Source,
    base-build,
    toolchain,
  ],
  # `needs` is kept for environments that build this recipe without pre-staged mirrors;
  # the bootstrap itself no longer downloads anything.
  needs =
    {
      dns = {},
      internet = {},
    } | Needs,

  # git rides along wherever the Go toolchain goes: GOPROXY's `|direct`
  # fallback (go.env above) fetches modules via VCS, and a sandbox without
  # git turns the fallback into "exec: git: executable file not found"
  # (observed pkgs#648: the fallback fired on a proxy reset and died here).
  runtime_deps = [git],

  cmd = "./build.sh",
  build_args = {
    include version,
  },

  outputs = {
    go_bin = { glob = "usr/bin/go" } | OutputBin,
    gofmt_bin = { glob = "usr/bin/gofmt" } | OutputBin,

    goroot_api_data = { glob = "usr/go/api/*" } | OutputData,
    goroot_bins = { glob = "usr/go/bin/*" } | OutputBin,
    goroot_lib_fips = { glob = "usr/go/lib/fips140/**" } | OutputData,
    goroot_lib_time = { glob = "usr/go/lib/time/**" } | OutputData,
    goroot_lib_wasm = { glob = "usr/go/lib/wasm/**" } | OutputData,
    goroot_misc = { glob = "usr/go/misc/**" } | OutputData,
    goroot_pkg_bins = { glob = "usr/go/pkg/tool/*/**" } | OutputBin,
    goroot_src = { glob = "usr/go/src/**", allow_executable = true } | OutputData,
    goroot_test = { glob = "usr/go/test/**" } | OutputData,

    goroot_goenv = { glob = "usr/go/go.env" } | OutputData,
    goroot_license = { glob = "usr/go/LICENSE" } | OutputData,
    goroot_patents = { glob = "usr/go/PATENTS" } | OutputData,
    goroot_version = { glob = "usr/go/VERSION" } | OutputData,

    includes = { glob = "usr/go/pkg/include/**" } | OutputData,
  },

  attrs =
    {
      upstream_version = version,
      license_spdx = "BSD-3-Clause",
      repology_project = "go",

      # When Go is used in a task environment, a `gocache` directory is created
      # in a persistent state directory, the path of which is set as GOCACHE.
      #
      # This ultimately allows Go to store intermediate build artifacts across
      # task environments which share the same state, speeding up builds.
      env_state_wiring = [
        {
          env_var = "GOCACHE",
          prefix = "gocache",
        },
        {
          env_var = "GOMODCACHE",
          prefix = "gomodcache",
        },
      ],
      source_provenance = {
        category = 'GithubRepo,
        owner = "golang",
        repo = "go",
      },
      build_cost_multiple = 2,
    } | Attrs,

  tests = {
    # crypto/tls accepts a trusted certificate and refuses an unknown CA or host name.
    tls_trust =
      {
        class = 'Standalone,
        test_deps = [bash-bootstrap, coreutils],
        cmds = [
          [
            "/bin/bash",
            "-c",
            m%"
              set -eu
              export HOME="$PWD" GOCACHE="$PWD/cache" GOTMPDIR="$PWD" GOPATH="$PWD/gopath" CGO_ENABLED=0 GOTOOLCHAIN=local
              cat > main.go <<'GO'
              package main

              import (
              	"crypto/tls"
              	"crypto/x509"
              	"errors"
              	"log"
              	"net/http"
              	"net/http/httptest"
              )

              func get(url string, cfg *tls.Config) error {
              	c := http.Client{Transport: &http.Transport{TLSClientConfig: cfg}}
              	r, err := c.Get(url)
              	if err == nil {
              		r.Body.Close()
              	}
              	return err
              }

              func main() {
              	s := httptest.NewTLSServer(http.NotFoundHandler())
              	defer s.Close()
              	roots := x509.NewCertPool()
              	roots.AddCert(s.Certificate())
              	if err := get(s.URL, &tls.Config{RootCAs: roots}); err != nil {
              		log.Fatal("trusted certificate refused: ", err)
              	}
              	var unknown x509.UnknownAuthorityError
              	if err := get(s.URL, &tls.Config{RootCAs: x509.NewCertPool()}); !errors.As(err, &unknown) {
              		log.Fatal("untrusted certificate: ", err)
              	}
              	var host x509.HostnameError
              	if err := get(s.URL, &tls.Config{RootCAs: roots, ServerName: "wrong.test"}); !errors.As(err, &host) {
              		log.Fatal("wrong host name: ", err)
              	}
              }
              GO
              go run main.go
            "%,
          ],
        ],
      } | Test,
  },
} | BuildSpec
