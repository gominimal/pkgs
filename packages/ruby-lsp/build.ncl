let { standaloneTest, Attrs, BuildSpec, Local, OutputBin, OutputData, Source, Test, .. } = import "minimal.ncl" in

let base = import "../base/build.ncl" in
let base-build = import "../base-build/build.ncl" in
let make = import "../make/build.ncl" in
let ruby = import "../ruby/build.ncl" in
let toolchain = import "../toolchain/build.ncl" in

let version = "0.26.11" in
# For tests: inside `tests`, `version` names the version test, not this string.
let pinned_version = version in
{
  name = "ruby-lsp",
  # Shopify's Ruby language server, vendored into its own gem dir at
  # build time. The complete RubyGems closure is pinned below as .gem
  # Sources and installed offline with `gem install --local`: a bare
  # `gem install ruby-lsp` would resolve its floating version ranges
  # (language_server-protocol ~> 3.17.0, rbs >= 3 < 5, ...) against
  # rubygems.org at build time, so two builds of the same spec could
  # pick different inputs. prism is vendored because ruby-lsp needs a 1.x
  # release and Ruby 4.1 ships 2.x; drop it once a ruby-lsp release accepts
  # prism 2 (Shopify/ruby-lsp#4307). logger and tsort are bundled gems in
  # Ruby 4.1, which build.sh's GEM_PATH hides, so they are vendored too.
  # rbs's jar-dependencies dep is JRuby-only and isn't needed. `make` is needed because prism and rbs compile native
  # extensions via mkmf, and neither base nor toolchain carries make.
  build_deps = [
    { file = "build.sh" } | Local,
    # Caps the composed bundle's ruby-lsp at this version (#799).
    { file = "pin-composed-ruby-lsp.rb" } | Local,
    {
      url = "https://rubygems.org/downloads/ruby-lsp-%{version}.gem",
      sha256 = "4cc8f1587237ff8c9031680b5491df901a82559eeaa1ae96863ffe700b32583d",
    } | Source,
    {
      url = "https://rubygems.org/downloads/language_server-protocol-3.17.0.6.gem",
      sha256 = "5ef2c0c138f8267e1bc631d3328347d354f96724b0af22f2c79516120443b7f0",
    } | Source,
    {
      url = "https://rubygems.org/downloads/logger-1.7.0.gem",
      sha256 = "196edec7cc44b66cfb40f9755ce11b392f21f7967696af15d274dde7edff0203",
    } | Source,
    {
      url = "https://rubygems.org/downloads/prism-1.9.0.gem",
      sha256 = "7b530c6a9f92c24300014919c9dcbc055bf4cdf51ec30aed099b06cd6674ef85",
    } | Source,
    {
      url = "https://rubygems.org/downloads/rbs-4.1.3.gem",
      sha256 = "0c4474a9751cdc14364bfad0b3e53678323bbdc2c31683b0445932867dbab8c4",
    } | Source,
    {
      url = "https://rubygems.org/downloads/tsort-0.2.0.gem",
      sha256 = "9650a793f6859a43b6641671278f79cfead60ac714148aabe4e3f0060480089f",
    } | Source,
    base-build,
    make,
    ruby,
    toolchain,
  ],

  # make + toolchain at *runtime* as well: ruby-lsp always starts through a
  # per-project composed bundle (`bundle install` at launch, see build.sh),
  # and that bundle contains native-extension gems (prism, rbs, debug,
  # io-console, ...) that mkmf must be able to compile in the session.
  # Without a compiler the install fails and eglot reports "server died".
  runtime_deps = [
    base,
    make,
    ruby,
    toolchain,
  ],

  cmd = "./build.sh",
  build_args = {
    include version,
  },

  outputs = {
    ruby-lsp = { glob = "usr/bin/ruby-lsp" } | OutputBin,
    gems = { glob = "usr/lib/ruby-lsp/**", allow_executable = true } | OutputData,
  },

  tests = {
    version = standaloneTest "ruby-lsp --version",

    # Guards the two regressions behind eglot's "server died": ruby-lsp
    # composes a per-project bundle at launch and runs `bundle install`,
    # which requires (1) the wrapper to select a writable GEM_HOME under
    # XDG_CACHE_HOME rather than the read-only vendored store, and (2) a
    # runtime env that can compile native-extension gems (prism, debug,
    # io-console, ...). The full composed startup needs rubygems.org for the
    # project's own gems, so it is not run here; these two offline checks
    # cover the failure modes we actually hit.
    composed_bundle_prereqs =
      {
        class = 'Standalone,
        test_deps = [],
        cmds = [
          ["/bin/bash", "-c", "export XDG_CACHE_HOME=/tmp/xdg; ruby-lsp --version && test -d /tmp/xdg/ruby-lsp/gems"],
          ["/bin/bash", "-c", "cd $(mktemp -d) && printf 'void Init_t(void) {}\\n' > t.c && printf 'require \"mkmf\"\\ncreate_makefile(\"t\")\\n' > extconf.rb && ruby extconf.rb && make && test -f t.so"],
        ],
      } | Test,

    # The vendored gems load together on this Ruby and index a class. Ruby's
    # own prism is outside the range ruby-lsp accepts, so the 1.x copy must win.
    indexes_ruby =
      {
        class = 'Standalone,
        test_deps = [],
        cmds = [
          [
            "/bin/bash",
            "-euc",
            m%"
              export GEM_PATH=/usr/lib/ruby-lsp/gems
              ruby -e '
                gem "ruby-lsp"
                require "ruby_lsp/internal"
                abort "prism #{Prism::VERSION}" unless Prism::VERSION.start_with?("1.")
                index = RubyIndexer::Index.new
                index.index_single(URI("file:///t.rb"), "class Foo; def bar; end; end")
                abort "Foo not indexed" unless index["Foo"]
                abort "bar not indexed" unless index["bar"]
              '
            "%,
          ],
        ],
      } | Test,

    # The composed Gemfile for an empty project caps ruby-lsp at the packaged
    # version.
    composed_bundle_caps_ruby_lsp =
      {
        class = 'Standalone,
        test_deps = [],
        cmds = [
          ["/bin/bash", "-c", "cd $(mktemp -d) && mkdir .ruby-lsp && ruby -I /usr/lib/ruby-lsp/gems/gems/ruby-lsp-%{pinned_version}/lib -e 'require \"ruby_lsp/setup_bundler\"; RubyLsp::SetupBundler.new(Dir.pwd, launcher: true).send(:write_custom_gemfile)' && grep -qxE 'gem \"ruby-lsp\", \">= [0-9.]+\", \"<= %{pinned_version}\", require: false, group: :development' .ruby-lsp/Gemfile"],
        ],
      } | Test,

    # The launcher runs the packaged ruby-lsp even when the cache holds a newer
    # one, or another copy of the same version (fakes that print "fake"). The
    # wrapper's _<version>_ argument covers the first, its GEM_PATH order the
    # second.
    launcher_ignores_cached_ruby_lsp =
      {
        class = 'Standalone,
        test_deps = [],
        cmds = [
          [
            "/bin/bash",
            "-euc",
            m%"
              for v in 99.0.0 %{pinned_version}; do
                export XDG_CACHE_HOME=$(mktemp -d)
                c=$XDG_CACHE_HOME/ruby-lsp/gems
                mkdir -p "$c/specifications" "$c/gems/ruby-lsp-$v/exe"
                printf '#!/usr/bin/env ruby\nputs "fake"\n' > "$c/gems/ruby-lsp-$v/exe/ruby-lsp"
                chmod +x "$c/gems/ruby-lsp-$v/exe/ruby-lsp"
                echo "Gem::Specification.new { |s| s.name = 'ruby-lsp'; s.version = '$v'; s.summary = 't'; s.authors = ['t']; s.files = []; s.bindir = 'exe'; s.executables = ['ruby-lsp'] }" > "$c/specifications/ruby-lsp-$v.gemspec"
                out=$(ruby-lsp --version)
                echo "cached $v: launcher ran $out"
                if [ "$out" != "%{pinned_version}" ]; then exit 1; fi
              done
            "%,
          ],
        ],
      } | Test,
  },

  attrs =
    {
      upstream_version = version,
      license_spdx = "MIT",
      source_provenance = {
        category = 'GithubRepo,
        owner = "Shopify",
        repo = "ruby-lsp",
      },
    } | Attrs,
} | BuildSpec
